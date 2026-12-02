// A reference's words: what is said in its sound, heard by the recognizer that hears a scene's take, with their
// times and the rate they are spoken at. The reference is not a take: nothing is written beside any scene, and no
// scene's `[narration]` is read or changed. The words go into a treatment as heard, and from there, once the user
// confirms it, into the scene's script, estimated at the measured rate; the reference's sound never plays in the
// scene.
import Foundation
import LivenKit
import Underling

public extension ReferenceReading {
    /// What a reference says: its words with their times, the rate they are spoken at in words a minute, and a line
    /// that says what was heard. An image or a movie with no sound has no words, and its line says so; that is a
    /// reading, never an error.
    struct Heard: Sendable {
        public var words: [Narration.Word]
        public var rate: Double?
        public var line: String
        /// The locale the words were heard in; none where nothing was heard.
        public var locale: String? = nil
    }

    /// The words of the reference at `url`, heard by `hear`, `Transcribing`'s recognizer unless a caller gives
    /// another. A reference whose sound cannot be heard throws `Transcribing.Unheard`, as a take does.
    static func words(of url: URL, status: @escaping Transcribing.Status = { _ in },
                      hear: Transcribing.Hear = Transcribing.recognizer) async throws -> Heard {
        let name = url.lastPathComponent
        if isDocument(url) { return Heard(words: [], rate: nil, line: "\(name) is a document, read as text, so it has no spoken words") }
        if isImage(url) { return Heard(words: [], rate: nil, line: "\(name) is a picture, so it has no spoken words") }
        guard await Attaching.hasSound(url) else {
            return Heard(words: [], rate: nil, line: "\(name) has no sound, so it has no spoken words")
        }
        let heard: Narration
        do { heard = try await hear(url, status) } catch { throw Transcribing.Unheard(take: name, why: "\(error)") }
        guard !heard.words.isEmpty else { return Heard(words: [], rate: nil, line: "no words were heard in \(name)") }
        let rate = speakingRate(heard.words)
        let count = heard.words.count == 1 ? "1 word" : "\(heard.words.count) words"
        return Heard(words: heard.words, rate: rate,
                     line: "\(count) heard in \(name), spoken at about \(Int(rate.rounded())) words a minute", locale: heard.locale)
    }

    /// The longest pause between two words counted as speaking, in seconds. A longer one is a silence between
    /// phrases, and only the word before it is counted.
    static var longestGap: Double { 1 }

    /// The rate `words` are spoken at, in words a minute: the words over the time spoken, each word's time from its
    /// start to the next word's start, or to its own end where the next comes after a silence, so silences between
    /// phrases do not slow it down. An estimate at this rate gives each word about the time it took.
    static func speakingRate(_ words: [Narration.Word]) -> Double {
        guard !words.isEmpty else { return Narration.defaultRate }
        var spoken = 0.0
        for (k, word) in words.enumerated() {
            let own = max(0, word.end - word.start)
            if k + 1 < words.count {
                let next = words[k + 1].start - word.start
                spoken += next - own > longestGap ? own : max(own, next)
            } else {
                spoken += own
            }
        }
        guard spoken > 0 else { return Narration.defaultRate }
        return 60 * Double(words.count) / spoken
    }
}
