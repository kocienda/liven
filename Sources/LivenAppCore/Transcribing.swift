// How a scene's words are made from its narration, the one way the command's `transcribe` and the app's attached
// script or take both make them: a take alone is heard, a script and a take are heard and paired, and a script alone
// is estimated from a speaking rate. Where a take cannot be heard it throws and nothing is made, since an estimate is
// not a take.
//
// The words already there are not thrown away. With a take and no script, the newly heard words are paired with them as
// a script's are: a word somebody confirmed or corrected keeps its text, a word still marked `heard` takes what the take
// says now, and every paired word keeps its card break; a word the take no longer says is dropped and reported, since
// the take is the truth about what was said, and a word only the new take says is kept, marked `heard`. With a script,
// the script's text wins, and only the card breaks are carried over from the words already there.
import Foundation
import LivenKit
import Underling

public enum Transcribing {
    /// What is said of a take while it is heard, a line at a time: the recognizer downloading its model, extracting
    /// the audio. The command prints each line; the app shows it in the turn that is running.
    public typealias Status = @Sendable (String) -> Void

    /// What hears a take, telling `Status` what it is doing meanwhile: Underling's recognizer, unless a caller gives
    /// another.
    public typealias Hear = @Sendable (URL, @escaping Status) async throws -> Narration

    public static let recognizer: Hear = { url, status in try await Recognizer.recognize(url, status: status) }

    /// A take as the words file names it: the file heard, and the path from the scene's folder it goes by.
    public struct Take: Equatable, Sendable {
        public var file: URL
        public var name: String

        public init(file: URL, name: String) {
            self.file = file
            self.name = name
        }
    }

    /// A script as the words file names it: its text, and the path from the scene's folder it goes by.
    public struct Script: Equatable, Sendable {
        public var text: String
        public var name: String

        public init(text: String, name: String) {
            self.text = text
            self.name = name
        }
    }

    /// The words made, and what is said of them: a first line, then one a word not paired.
    public struct Made: Sendable {
        public var narration: Narration
        public var report: [String]
    }

    /// A take that could not be heard: nothing was made.
    public struct Unheard: Error, CustomStringConvertible {
        public let take: String
        public let why: String
        public var description: String { "\(take) could not be heard: \(why)" }
    }

    /// The words of a take, a script, or both. At least one is given. A script is read as spoken prose, its headings,
    /// tables, rules, code and comments left out, and the report's first line says how many lines were; a script with
    /// no spoken word is refused before a take is heard. `present` is the words file as it stands, whose corrections
    /// and card breaks the new words keep. `status` hears what the recognizer says while a take is heard.
    public static func make(take: Take?, script: Script?, rate: Double?, present: Narration? = nil,
                            status: @escaping Status = { _ in }, hear: Hear = recognizer) async throws -> Made {
        let made = try await fresh(take: take, script: script, rate: rate, present: present, status: status, hear: hear)
        guard let present, !present.words.isEmpty, script != nil else { return made }
        var carried = made
        carried.narration.words = keepingBreaks(of: present, in: made.narration.words)
        return carried
    }

    /// The words made, with nothing carried from the words already there but a take's corrections, which `make`'s
    /// take-alone path keeps itself.
    static func fresh(take: Take?, script: Script?, rate: Double?, present: Narration?, status: @escaping Status,
                      hear: Hear) async throws -> Made {
        let spoken = script.map { Narration.spoken(script: $0.text) }
        if let script, let spoken, spoken.words.isEmpty {
            throw LivenError("\(script.name) holds no spoken text"
                + (spoken.linesLeftOut == 1 ? ": its one line is a heading, a table row, a rule, code or a comment" : spoken.linesLeftOut > 1 ? ": its \(spoken.linesLeftOut) lines are headings, table rows, rules, code or comments" : ""))
        }
        let leftOut = spoken.map { $0.linesLeftOut > 0 ? "; \(lines($0.linesLeftOut)) of the script left out as not spoken" : "" } ?? ""
        if let take {
            var heard: Narration
            do { heard = try await hear(take.file, status) } catch { throw Unheard(take: take.name, why: "\(error)") }
            heard.source = take.name
            guard let script else {
                guard let present, !present.words.isEmpty else {
                    return Made(narration: heard, report: ["\(heard.words.count) words heard in \(take.name)"])
                }
                return keepingCorrections(of: present, in: heard, take: take.name)
            }
            let aligned = Narration.aligned(script: spoken?.words ?? [], take: heard)
            let narration = aligned.narration
            let paired = narration.words.count - aligned.unscripted.count - aligned.unheard.count
            var report = ["the words of \(script.name) at the times heard in \(take.name): \(paired) paired, \(aligned.unheard.count) not heard, \(aligned.unscripted.count) heard but not in the script\(leftOut)"]
            for w in aligned.unheard { report.append("  not heard in the take: \"\(w.text)\", given \(NarrationWords.time(w.start)) to \(NarrationWords.time(w.end))") }
            for w in aligned.unscripted { report.append("  heard but not in the script: \"\(w.text)\" at \(NarrationWords.time(w.start)), kept and marked heard") }
            return Made(narration: narration, report: report)
        }
        guard let script else { throw LivenError("there is nothing to make words from: a take, a script, or both") }
        let rate = rate ?? Narration.defaultRate
        let narration = Narration.estimated(script: script.text, rate: rate, source: script.name)
        return Made(narration: narration, report: ["\(narration.words.count) words of \(script.name), their times estimated at \(Int(rate.rounded())) words a minute until a take is heard\(leftOut)"])
    }

    static func lines(_ n: Int) -> String { n == 1 ? "1 line" : "\(n) lines" }

    /// A take heard again, paired with the words already there: in each run of old and new words paired with one
    /// another, where every old word is still `heard` the new words stand as heard, and otherwise the old words stand
    /// with their text and marks at the new times, less `estimated`, since the take now says them; each run keeps its
    /// old last word's break. A new word paired with nothing is kept, marked `heard`, and an old word paired with
    /// nothing is dropped and reported.
    static func keepingCorrections(of present: Narration, in heard: Narration, take: String) -> Made {
        let old = present.words
        let aligned = Narration.aligned(script: old.map(\.text), take: heard)
        // The new times of each old word that was paired.
        var timed: [Int: Narration.Word] = [:]
        for (word, origin) in zip(aligned.narration.words, aligned.origins) {
            if let origin { timed[origin] = word }
        }
        let runAt = Dictionary(aligned.runs.compactMap { run in run.heard.first.map { ($0, run) } }, uniquingKeysWith: { a, _ in a })
        let inRun = Set(aligned.runs.flatMap(\.heard))
        var words: [Narration.Word] = []
        var kept = 0, new = 0
        for h in heard.words.indices {
            if let run = runAt[h] {
                let lastBreak = run.script.last.map { old[$0].break } ?? false
                if run.script.allSatisfy({ old[$0].heard }) {
                    let said = run.heard.map { i -> Narration.Word in
                        var w = heard.words[i]
                        w.heard = true
                        w.break = false
                        return w
                    }
                    words += said
                } else {
                    for s in run.script {
                        var w = old[s]
                        w.start = timed[s]?.start ?? w.start
                        w.end = timed[s]?.end ?? w.end
                        w.break = false
                        w.estimated = false
                        words.append(w)
                        if !w.heard { kept += 1 }
                    }
                }
                words[words.count - 1].break = lastBreak
            } else if !inRun.contains(h) {
                var w = heard.words[h]
                w.heard = true
                words.append(w)
                new += 1
            }
        }
        let paired = Set(aligned.runs.flatMap(\.script))
        let dropped = old.indices.filter { !paired.contains($0) }
        var narration = heard
        narration.words = words
        var report = ["\(words.count) words heard in \(take), paired with the words already there: \(kept) confirmed or corrected kept, \(dropped.count) no longer said, \(new) said for the first time"]
        for i in dropped { report.append("  no longer said in the take, dropped: \"\(old[i].text)\", was at \(NarrationWords.time(old[i].start))") }
        return Made(narration: narration, report: report)
    }

    /// New words with the card breaks of the words already there: the two are aligned, and in each run of paired
    /// words the new last word takes the old last word's break and the others none. A new word paired with nothing
    /// keeps the break it was made with.
    static func keepingBreaks(of present: Narration, in words: [Narration.Word]) -> [Narration.Word] {
        var out = words
        let aligned = Narration.aligned(script: words.map(\.text), take: present)
        for run in aligned.runs {
            guard let last = run.script.last else { continue }
            for s in run.script { out[s].break = false }
            out[last].break = run.heard.last.map { present.words[$0].break } ?? false
        }
        return out
    }

    /// The words file at `url` as it stands, whose corrections and breaks new words keep: nil where there is none or it
    /// does not read, as words made over it then replace it whole, as they always did.
    public static func present(at url: URL) -> Narration? {
        try? Narration.load(url)
    }

    /// The words of a scene's `[narration]`, its take and script read from the scene's folder, keeping what
    /// `present`, the words file as it stands, holds.
    public static func make(scene: URL, settings: NarrationSettings, present: Narration? = nil,
                            status: @escaping Status = { _ in }, hear: Hear = recognizer) async throws -> Made {
        let folder = scene.deletingLastPathComponent()
        let script: Script? = try settings.script.map { path in
            let url = folder.appendingPathComponent(path)
            guard FileManager.default.fileExists(atPath: url.path) else { throw LivenError("`narration.script` names \(path), which is not there") }
            return Script(text: try String(contentsOf: url, encoding: .utf8), name: path)
        }
        let take: Take? = try settings.audio.map { path in
            let url = folder.appendingPathComponent(path)
            guard FileManager.default.fileExists(atPath: url.path) else { throw LivenError("`narration.audio` names \(path), which is not there") }
            return Take(file: url, name: path)
        }
        return try await make(take: take, script: script, rate: settings.rate, present: present, status: status, hear: hear)
    }
}
