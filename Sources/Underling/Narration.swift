// Underling's narration: the words of something spoken, each with the time it was spoken, and the file they are kept in.
//
// The file is Phraso's words file, `<name>.words.json`: `source`, `duration`, `locale` and `words`, each word `text`,
// `start`, `end` and `break`. Phraso and Liven read and write the same file, so a word corrected in one app opens in the
// other. Three marks join it here, each written only when true, as `break` is: a word's `heard`, which says it came from
// the recognizer and nothing has confirmed it, a word's `estimated`, which says the script was rewritten there after the
// take and its time is estimated between the heard words either side, and the file's `estimated`, which says its times
// came from a speaking rate rather than a take. A reader that does not know them ignores them, as Phraso's does. A key this reader does not
// know is ignored too, never refused.
import Foundation

/// The words of a narration with their times, as the words file holds them.
public struct Narration: Codable, Equatable, Sendable {
    /// One spoken word and when it was spoken, in seconds from the start of the take.
    public struct Word: Codable, Equatable, Sendable {
        public var text: String
        public var start: Double
        public var end: Double
        /// A caption card ends after this word. Written as `"break": true`, and only when set.
        public var `break`: Bool
        /// The word came from the recognizer and no script or person has confirmed it. Written only when set.
        public var heard: Bool
        /// The script was rewritten here after the take, so the word's time is estimated between its heard neighbors and
        /// the take wants recording again. Written only when set.
        public var estimated: Bool

        public init(_ text: String, _ start: Double, _ end: Double, break: Bool = false, heard: Bool = false,
                    estimated: Bool = false) {
            self.text = text
            self.start = start
            self.end = end
            self.break = `break`
            self.heard = heard
            self.estimated = estimated
        }

        private enum CodingKeys: String, CodingKey { case text, start, end, `break`, heard, estimated }

        public init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            text = try c.decode(String.self, forKey: .text)
            start = try c.decode(Double.self, forKey: .start)
            end = try c.decode(Double.self, forKey: .end)
            `break` = try c.decodeIfPresent(Bool.self, forKey: .break) ?? false
            heard = try c.decodeIfPresent(Bool.self, forKey: .heard) ?? false
            estimated = try c.decodeIfPresent(Bool.self, forKey: .estimated) ?? false
        }

        public func encode(to encoder: Encoder) throws {
            var c = encoder.container(keyedBy: CodingKeys.self)
            try c.encode(text, forKey: .text)
            try c.encode(start, forKey: .start)
            try c.encode(end, forKey: .end)
            if `break` { try c.encode(true, forKey: .break) }
            if heard { try c.encode(true, forKey: .heard) }
            if estimated { try c.encode(true, forKey: .estimated) }
        }
    }

    /// The take the words were heard in, or the script they were estimated from.
    public var source: String
    /// The take's length in seconds.
    public var duration: Double
    /// The language the words are in, as a locale identifier such as `en-US`.
    public var locale: String
    public var words: [Word]
    /// The times came from a speaking rate, not a take. Written as `"estimated": true`, and only when set.
    public var estimated: Bool

    public init(source: String, duration: Double, locale: String, words: [Word], estimated: Bool = false) {
        self.source = source
        self.duration = duration
        self.locale = locale
        self.words = words
        self.estimated = estimated
    }

    private enum CodingKeys: String, CodingKey { case source, duration, locale, words, estimated }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        source = try c.decode(String.self, forKey: .source)
        duration = try c.decode(Double.self, forKey: .duration)
        locale = try c.decode(String.self, forKey: .locale)
        words = try c.decode([Word].self, forKey: .words)
        estimated = try c.decodeIfPresent(Bool.self, forKey: .estimated) ?? false
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(source, forKey: .source)
        try c.encode(duration, forKey: .duration)
        try c.encode(locale, forKey: .locale)
        try c.encode(words, forKey: .words)
        if estimated { try c.encode(true, forKey: .estimated) }
    }

    /// Reads a words file.
    public static func load(_ url: URL) throws -> Narration {
        try decode(Data(contentsOf: url))
    }

    /// Reads a words file's bytes.
    public static func decode(_ data: Data) throws -> Narration {
        try JSONDecoder().decode(Narration.self, from: data)
    }

    /// The file's bytes, laid out as Phraso writes them: indented, keys sorted, slashes left alone.
    public func encoded() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return try encoder.encode(self)
    }

    /// Writes the words file.
    public func write(to url: URL) throws {
        try encoded().write(to: url, options: .atomic)
    }
}
