// How a scene's words are made from its narration, the one way the command's `transcribe` and the app's attached
// script or take both make them: a take alone is heard, a script and a take are heard and paired, and a script alone
// is estimated from a speaking rate. Where a take cannot be heard it throws and nothing is made, since an estimate is
// not a take.
import Foundation
import LivenKit
import Underling

public enum Transcribing {
    /// What hears a take: Underling's recognizer, unless a caller gives another.
    public typealias Hear = @Sendable (URL) async throws -> Narration

    public static let recognizer: Hear = { url in try await Recognizer.recognize(url) }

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

    /// The words of a take, a script, or both. At least one is given.
    public static func make(take: Take?, script: Script?, rate: Double?, hear: Hear = recognizer) async throws -> Made {
        if let take {
            var heard: Narration
            do { heard = try await hear(take.file) } catch { throw Unheard(take: take.name, why: "\(error)") }
            heard.source = take.name
            guard let script else { return Made(narration: heard, report: ["\(heard.words.count) words heard in \(take.name)"]) }
            let aligned = Narration.aligned(script: script.text, take: heard)
            let narration = aligned.narration
            let paired = narration.words.count - aligned.unscripted.count - aligned.unheard.count
            var report = ["the words of \(script.name) at the times heard in \(take.name): \(paired) paired, \(aligned.unheard.count) not heard, \(aligned.unscripted.count) heard but not in the script"]
            for w in aligned.unheard { report.append("  not heard in the take: \"\(w.text)\", given \(NarrationWords.time(w.start)) to \(NarrationWords.time(w.end))") }
            for w in aligned.unscripted { report.append("  heard but not in the script: \"\(w.text)\" at \(NarrationWords.time(w.start)), kept and marked heard") }
            return Made(narration: narration, report: report)
        }
        guard let script else { throw LivenError("there is nothing to make words from: a take, a script, or both") }
        let rate = rate ?? Narration.defaultRate
        let narration = Narration.estimated(script: script.text, rate: rate, source: script.name)
        return Made(narration: narration, report: ["\(narration.words.count) words of \(script.name), their times estimated at \(Int(rate.rounded())) words a minute until a take is heard"])
    }

    /// The words of a scene's `[narration]`, its take and script read from the scene's folder.
    public static func make(scene: URL, settings: NarrationSettings, hear: Hear = recognizer) async throws -> Made {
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
        return try await make(take: take, script: script, rate: settings.rate, hear: hear)
    }
}
