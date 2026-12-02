// A scene's narration: the words spoken over it with their times, read from `<scene>.words.json`, and the beats that
// quote them.
//
// A beat in `[beats]` may be a table that quotes the narration instead of a number:
//
//     [beats]
//     picture = { cue = "comes back as a picture", on = "picture" }
//
// and it is worked out to that word's time before anything reads `[beats]`, so every act that names the beat, with or
// without an offset, follows the words. A quote matches whole consecutive words with case and punctuation ignored,
// and must match exactly once, or `nth` picks among several. A hyphen or a dash inside a word divides it for comparing,
// so `on-device` matches a quote of "on device" as well as "on-device", and `on = "device"` lands on it. A scene
// with no quoting beat never opens the words file.
//
// The engine reads the words file itself and takes only each word's text, start, end and `estimated` mark, and the
// file's `estimated`. A word's mark says the script was rewritten there after the take, so its time is estimated between
// heard words and the take wants recording again there; `wanting` is the runs of such words. It never writes the file:
// Underling's words type does, so the marks it keeps survive.
import Foundation

/// The words of a narration with their times, as a scene reads them.
public struct NarrationWords: Equatable, Sendable {
    /// One spoken word and when it was spoken, in seconds.
    public struct Word: Equatable, Sendable {
        public var text: String
        public var start: Double
        public var end: Double
        /// The script was rewritten here after the take: the time is estimated between heard words.
        public var estimated: Bool

        public init(_ text: String, _ start: Double, _ end: Double, estimated: Bool = false) {
            self.text = text
            self.start = start
            self.end = end
            self.estimated = estimated
        }
    }

    /// A stretch of the narration printed as one line: a sentence, the words before a pause, or twelve words.
    public struct Line: Equatable, Sendable {
        /// The line's words, as indices into `words`.
        public var words: Range<Int>
        public var start: Double
        public var end: Double
        public var text: String
    }

    /// One place a phrase is spoken: its words, as indices into `words`, and the line it is in.
    public struct Match: Equatable, Sendable {
        public var words: Range<Int>
        public var start: Double
        public var end: Double
        public var line: Line
    }

    public var words: [Word]
    /// The times came from a speaking rate, not a take.
    public var estimated: Bool
    /// The file the words were read from, where they were.
    public var file: URL?

    public init(words: [Word], estimated: Bool = false, file: URL? = nil) {
        self.words = words
        self.estimated = estimated
        self.file = file
    }

    /// The runs of words marked `estimated`, as indices into `words`: each a stretch rewritten after the take.
    public var wanting: [Range<Int>] {
        var runs: [Range<Int>] = []
        var i = 0
        while i < words.count {
            guard words[i].estimated else {
                i += 1
                continue
            }
            var j = i
            while j < words.count && words[j].estimated { j += 1 }
            runs.append(i..<j)
            i = j
        }
        return runs
    }

    /// Reads a words file: Phraso's format, of which only `words` (each word's `text`, `start`, `end` and
    /// `estimated`) and the file's `estimated` are read. Any other key is passed over.
    public static func read(_ url: URL) throws -> NarrationWords {
        let data: Data
        do { data = try Data(contentsOf: url) } catch {
            throw LivenError("the words file \(url.lastPathComponent) does not read: \(error.localizedDescription)")
        }
        guard let object = try? JSONSerialization.jsonObject(with: data), let top = object as? [String: Any] else {
            throw LivenError("the words file \(url.lastPathComponent) is not a JSON object")
        }
        guard let list = top["words"] as? [Any] else {
            throw LivenError("the words file \(url.lastPathComponent) has no `words` list")
        }
        var words: [Word] = []
        for (i, item) in list.enumerated() {
            guard let w = item as? [String: Any], let text = w["text"] as? String,
                  let start = Table.double(w["start"]), let end = Table.double(w["end"]) else {
                throw LivenError("the words file \(url.lastPathComponent): word \(i + 1) needs `text`, `start` and `end`")
            }
            words.append(Word(text, start, end, estimated: w["estimated"] as? Bool == true))
        }
        return NarrationWords(words: words, estimated: top["estimated"] as? Bool == true, file: url)
    }

    /// A word as it is compared: its letters and digits, in lowercase, with everything else dropped. Underling's
    /// `Narration.comparable` is the same rule, and a test holds the two equal.
    public static func comparable(_ word: String) -> String {
        String(String.UnicodeScalarView(word.lowercased().unicodeScalars.filter {
            CharacterSet.alphanumerics.contains($0)
        }))
    }

    /// A word as it is compared, divided at each hyphen or dash inside it: `on-device` is `on` and `device`. A part
    /// with no letter or digit is left out, so a word with none gives no parts. An apostrophe or a slash divides
    /// nothing. Underling's `Narration.comparableParts` is the same rule, and a test holds the two equal.
    public static func comparableParts(_ word: String) -> [String] {
        word.split(whereSeparator: { $0.unicodeScalars.contains { $0.properties.generalCategory == .dashPunctuation } })
            .map { comparable(String($0)) }.filter { !$0.isEmpty }
    }

    /// A phrase's words as they are compared, each divided at its hyphens and dashes, a token with no letter or digit
    /// left out.
    public static func comparableWords(_ phrase: String) -> [String] {
        phrase.split(whereSeparator: { $0.isWhitespace }).flatMap { comparableParts(String($0)) }
    }

    /// The narration as lines: a line ends after a word that ends a sentence, before a pause of `pause` seconds or
    /// more, or after `most` words.
    public func lines(pause: Double = 0.6, most: Int = 12) -> [Line] {
        var out: [Line] = []
        var first = 0
        for i in words.indices {
            let last = i == words.count - 1
            let ends = NarrationWords.endsSentence(words[i].text)
                || (!last && words[i + 1].start - words[i].end >= pause)
                || i - first + 1 >= most
            if ends || last {
                out.append(line(first..<(i + 1)))
                first = i + 1
            }
        }
        return out
    }

    func line(_ range: Range<Int>) -> Line {
        Line(words: range, start: words[range.lowerBound].start, end: words[range.upperBound - 1].end,
             text: words[range].map(\.text).joined(separator: " "))
    }

    static func endsSentence(_ text: String) -> Bool {
        let closing: Set<Character> = ["\"", "'", "”", "’", ")", "]", "*", "_"]
        guard let mark = text.reversed().first(where: { !closing.contains($0) }) else { return false }
        return ".!?…".contains(mark)
    }

    /// The narration's words as they are compared, a part each: the word it is a part of, and whether it is that
    /// word's first and its last part.
    func spokenParts() -> [(index: Int, part: String, first: Bool, last: Bool)] {
        words.indices.flatMap { i -> [(index: Int, part: String, first: Bool, last: Bool)] in
            let parts = NarrationWords.comparableParts(words[i].text)
            return parts.enumerated().map { k, p in (i, p, k == 0, k == parts.count - 1) }
        }
    }

    /// Every place the phrase is spoken: its words as whole consecutive words of the narration, with case and
    /// punctuation ignored and each word divided at its hyphens and dashes, so `on device` and `on-device` match
    /// either way. A match starts at a word's first part and ends at a word's last. A narration word with no letter or
    /// digit in it is passed over. Empty for a phrase with no word in it.
    public func find(_ phrase: String) -> [Match] {
        let quote = NarrationWords.comparableWords(phrase)
        guard !quote.isEmpty else { return [] }
        let spoken = spokenParts()
        guard spoken.count >= quote.count else { return [] }
        let lines = self.lines()
        var out: [Match] = []
        for s in 0...(spoken.count - quote.count) where spoken[s].first && spoken[s + quote.count - 1].last
            && (0..<quote.count).allSatisfy({ spoken[s + $0].part == quote[$0] }) {
            let range = spoken[s].index..<(spoken[s + quote.count - 1].index + 1)
            let line = lines.first { $0.words.contains(range.lowerBound) } ?? self.line(range)
            out.append(Match(words: range, start: words[range.lowerBound].start, end: words[range.upperBound - 1].end, line: line))
        }
        return out
    }

    /// The lines that share the most words with a phrase, at most `count`, earliest first among equals; the first
    /// lines where none shares a word.
    public func nearest(_ phrase: String, count: Int = 3) -> [Line] {
        let quote = Set(NarrationWords.comparableWords(phrase))
        let lines = self.lines()
        let scored = lines.map { line in
            (line, Set(words[line.words].flatMap { NarrationWords.comparableParts($0.text) }).intersection(quote).count)
        }
        let sharing = scored.filter { $0.1 > 0 }.sorted { $0.1 != $1.1 ? $0.1 > $1.1 : $0.0.start < $1.0.start }
        return Array((sharing.isEmpty ? lines : sharing.map(\.0)).prefix(count))
    }

    /// A time as the narration's refusals and listings write it: seconds to two places.
    public static func time(_ t: Double) -> String { String(format: "%.2f s", t) }

    /// A time at the head of a listed line: seconds to two places, set right in seven places so the lines align.
    public static func spokenAt(_ t: Double) -> String { String(format: "%7.2f s", t) }

    /// The narration as `liven words` prints it: a header naming the file `name`, its count of words and lines, where
    /// it ends and whether its times are estimated, then each line with its start.
    public func listing(name: String) -> [String] {
        let lines = self.lines()
        let end = words.last.map { ", to \(NarrationWords.time($0.end))" } ?? ""
        let header = "\(name): \(words.count) word\(words.count == 1 ? "" : "s") in \(lines.count) line\(lines.count == 1 ? "" : "s")\(end)"
            + (estimated ? ", estimated from a speaking rate" : "")
        return [header] + lines.map { "\(NarrationWords.spokenAt($0.start))  \($0.text)" }
    }

    /// Where `phrase` is spoken, as `liven words --find` prints it: a line a place, its start, the words quoted and the
    /// line they are in; or, where it is not spoken in the file `name`, a sentence saying so with the nearest lines,
    /// and `spoken` false.
    public func found(_ phrase: String, name: String) -> (lines: [String], spoken: Bool) {
        let matches = find(phrase)
        guard !matches.isEmpty else {
            let near = nearest(phrase).map { "\(NarrationWords.spokenAt($0.start))  \($0.text)" }
            return (["\"\(phrase)\" is not spoken in \(name)" + (near.isEmpty ? "" : "; the nearest lines:")] + near, false)
        }
        return (matches.map { m in
            "\(NarrationWords.spokenAt(m.start))  \"\(words[m.words].map(\.text).joined(separator: " "))\"  in: \(m.line.text)"
        }, true)
    }

    /// The place in these words of the word the beat `name`'s cue table lands on: what its `cue`, `on` and `nth`
    /// pick, refused as the scene refuses it.
    public func landing(ofBeat name: String, cue: [String: Any]) throws -> Int {
        guard let table = try Table([name: cue], path: "beats").table(name) else { throw LivenError("beats.\(name) is not a cue") }
        return try Cues.landing(of: table, in: self).word
    }
}

/// What a scene's `[narration]` says: the take and the script the commands make the words file from, as paths from the
/// scene's folder, and the speaking rate an estimate uses. The engine checks it and draws nothing from it.
public struct NarrationSettings: Equatable, Sendable {
    public var audio: String?
    public var script: String?
    /// Words per minute.
    public var rate: Double?

    public init(audio: String? = nil, script: String? = nil, rate: Double? = nil) {
        self.audio = audio
        self.script = script
        self.rate = rate
    }

    /// The `[narration]` of the scene file at `url`, checked; nil where it has none. The scene is not drawn.
    public static func read(scene url: URL) throws -> NarrationSettings? {
        try read(sceneValues(try String(contentsOf: url, encoding: .utf8), at: url))
    }

    /// A scene's `[narration]`, checked; nil where it has none.
    public static func read(_ values: [String: Any]) throws -> NarrationSettings? {
        guard values["narration"] != nil else { return nil }
        guard let t = try Table(values, path: "").table("narration") else { return nil }
        try t.only(["audio", "script", "rate"])
        var out = NarrationSettings()
        for key in ["audio", "script"] {
            guard let s = try t.string(key) else { continue }
            guard !s.trimmingCharacters(in: .whitespaces).isEmpty else {
                throw LivenError("\(t.here(key)) is a path from the movie's folder, not empty")
            }
            if key == "audio" { out.audio = s } else { out.script = s }
        }
        if let r = try t.number("rate") {
            guard r > 0, r.isFinite else { throw LivenError("\(t.here("rate")) is words per minute, a number above 0") }
            out.rate = r
        }
        return out
    }
}

/// The beats of a scene that quote its narration, worked out to the times of the words they land on.
enum Cues {
    /// What working out the cues gave: the names of the beats that quoted, and the words, where they were read.
    struct Resolved {
        var cued: [String] = []
        var words: NarrationWords?
    }

    /// `values` with every beat that quotes the narration replaced by its time, in the take's time. `words` is asked
    /// for only where a beat quotes or a breakdown's shots need the words (`Breakdown.needsWords`), so a scene with
    /// neither never opens the words file; it gives nil where there are no words.
    static func resolve(_ values: inout [String: Any], breakdown: Breakdown? = nil, words: () throws -> NarrationWords?) throws -> Resolved {
        var beats = values["beats"] as? [String: Any] ?? [:]
        let quotes = beats.values.contains(where: { $0 is [String: Any] })
        guard quotes || (breakdown?.needsWords(values) ?? false) else { return Resolved() }
        let table = Table(beats, path: "beats")
        var resolved = Resolved()
        let narration = try words()
        resolved.words = narration
        guard quotes else { return resolved }
        for name in beats.keys.sorted() {
            guard let cue = try? table.table(name) else { continue }
            guard let narration else {
                throw LivenError("\(table.here(name)) quotes the narration, but the movie has no words: there is no \(Cues.wordsName) beside it and none was handed in (`liven transcribe` makes one)")
            }
            beats[name] = try time(of: cue, in: narration)
            resolved.cued.append(name)
        }
        resolved.words = narration
        values["beats"] = beats
        return resolved
    }

    static let wordsName = "`<movie>.words.json`"

    /// The time a beat's cue lands on.
    static func time(of cue: Table, in narration: NarrationWords) throws -> Double {
        let (word, atEnd) = try landing(of: cue, in: narration)
        return atEnd ? narration.words[word].end : narration.words[word].start
    }

    /// The word a beat's cue lands on, by its place in the narration, and whether on its end rather than its start.
    static func landing(of cue: Table, in narration: NarrationWords) throws -> (word: Int, atEnd: Bool) {
        try cue.only(["cue", "on", "edge", "nth"])
        guard let quote = cue.values["cue"] as? String, !NarrationWords.comparableWords(quote).isEmpty else {
            throw LivenError("\(cue.here("cue")) is the words of the narration the beat lands on, as `cue = \"comes back as a picture\"`")
        }
        let quoted = NarrationWords.comparableWords(quote)
        var at = 0
        if let on = cue.values["on"] {
            guard let word = on as? String else { throw LivenError("\(cue.here("on")) is a word of the quote, as a string") }
            // `on` names a word of the quote; a hyphenated one is its parts in a row, and the beat lands on the first.
            let wanted = NarrationWords.comparableParts(word)
            guard !wanted.isEmpty, wanted.count <= quoted.count,
                  let k = (0...(quoted.count - wanted.count)).first(where: { Array(quoted[$0..<($0 + wanted.count)]) == wanted }) else {
                throw LivenError("\(cue.here("on")) is \"\(word)\", which is not a word of the quote \"\(quote)\"")
            }
            at = k
        }
        var atEnd = false
        if let edge = cue.values["edge"] {
            guard let e = edge as? String, e == "start" || e == "end" else {
                throw LivenError("\(cue.here("edge")) is \"start\" or \"end\": which edge of the word the beat lands on")
            }
            atEnd = e == "end"
        }
        var nth: Int?
        if cue.values["nth"] != nil {
            guard let n = Table.double(cue.values["nth"]), n >= 1, n == n.rounded(), n < 1_000_000 else {
                throw LivenError("\(cue.here("nth")) is a whole number from 1: which of the places the quote is spoken")
            }
            nth = Int(n)
        }
        let matches = narration.find(quote)
        let place = { (m: NarrationWords.Match) in "\(NarrationWords.time(m.start)) \"\(m.line.text)\"" }
        if matches.isEmpty {
            let near = narration.nearest(quote).map { "\(NarrationWords.time($0.start)) \"\($0.text)\"" }
            throw LivenError("\(cue.here("cue")) quotes \"\(quote)\", which the narration does not say"
                + (near.isEmpty ? " (it has no words)" : "; the nearest lines: " + near.joined(separator: "; ")))
        }
        let match: NarrationWords.Match
        if let nth {
            guard nth <= matches.count else {
                throw LivenError("\(cue.here("nth")) is \(nth), but the narration says \"\(quote)\" \(times(matches.count)): " + matches.map(place).joined(separator: "; "))
            }
            match = matches[nth - 1]
        } else {
            guard matches.count == 1 else {
                throw LivenError("\(cue.here("cue")) quotes \"\(quote)\", which the narration says \(times(matches.count)): " + matches.map(place).joined(separator: "; ") + "; say which with `nth`, or quote more words")
            }
            match = matches[0]
        }
        // A match is whole words, so the k-th compared part of the quote is the k-th part of the match's words.
        let spoken = match.words.flatMap { i in NarrationWords.comparableParts(narration.words[i].text).map { _ in i } }
        return (spoken[at], atEnd)
    }

    static func times(_ n: Int) -> String { n == 2 ? "twice" : "\(n) times" }
}
