// A script or a take sent with a prompt made the scene's narration: the take copied into `audio/` beside the scene,
// the script as `<scene>.script.md`, `[narration]` written to name them, and the words file made from what the scene
// then has, by the one way words are made (`Transcribing`). All of it is worked out before anything is written, from
// the attached files where they stand, so the whole is one change, written together and undone together. A scene has
// one narration: a second take or script stands in for the first, whose file stays in the folder.
import Foundation
import LivenKit
import Underling

/// The narration a sent attachment makes, as files before and after. Making one writes nothing.
public struct NarrationChange: Equatable {
    /// A take copied beside the scene.
    public struct TakeCopy: Equatable {
        public let from: URL
        public let to: URL
        /// False where the same bytes are there already, so nothing is copied and nothing is taken away on undo.
        public let copies: Bool
    }

    public var name: String { "Set Narration" }
    public let take: TakeCopy?
    /// The script's copy, where one is written, then the words file.
    public let files: [FileWrite]
    /// The words file beside the scene, whether or not its text changes.
    public let wordsFile: URL
    /// The scene's `[narration]`, where it changes.
    public let scene: FileChange?
    /// What the scene's narration now says.
    public let settings: NarrationSettings
    /// What is said of the words made: a first line, then one a word not paired.
    public let report: [String]

    /// Every file checked against what the change was made from; nothing is written.
    public func check() throws {
        try scene?.check()
        for write in files {
            let now = try? String(contentsOf: write.file, encoding: .utf8)
            guard now == write.before else { throw LivenError("\(write.file.lastPathComponent) changed since it was read; nothing was changed") }
        }
    }

    /// The take copied and the script and words written, and nothing else: for a caller that writes the scene through
    /// its own edit path, as an open document does. Where one fails, what was written is taken back.
    public func writeFiles() throws {
        var done: [FileWrite] = []
        do {
            if let take, take.copies {
                try FileManager.default.createDirectory(at: take.to.deletingLastPathComponent(), withIntermediateDirectories: true)
                try FileManager.default.copyItem(at: take.from, to: take.to)
            }
            for write in files {
                try write.apply()
                done.append(write)
            }
        } catch {
            for write in done.reversed() { try? write.reversed.apply() }
            if let take, take.copies { try? FileManager.default.removeItem(at: take.to) }
            throw error
        }
    }

    /// The script and words put back as they were and the take's copy taken away, and nothing else.
    public func removeFiles() throws {
        for write in files.reversed() { try write.reversed.apply() }
        if let take, take.copies, FileManager.default.fileExists(atPath: take.to.path) {
            try FileManager.default.removeItem(at: take.to)
        }
    }

    /// The whole change written: every file checked first, then the files, then the scene, the files taken back
    /// where the scene cannot be written.
    public func perform() throws {
        try check()
        try writeFiles()
        do { try scene?.write() } catch {
            try? removeFiles()
            throw error
        }
    }

    /// The whole change undone: the scene put back, then the files.
    public func undo() throws {
        try scene?.reversed.check()
        try scene?.reversed.write()
        try removeFiles()
    }
}

public enum Narrating {
    /// Whether sending these attachments sets the scene's narration: one of them is a script or a take.
    public static func narrates(_ attachments: [Attachment]) -> Bool {
        attachments.contains { $0.kind == .text || $0.kind == .audio }
    }

    /// Where a scene's script is copied: `<scene>.script.md` beside it.
    public static func scriptFile(for scene: URL) -> URL {
        scene.deletingPathExtension().appendingPathExtension("script.md")
    }

    /// The words file a scene's script alone makes, where the one there is missing or out of step: for a scene whose
    /// `[narration]` names a script and no take, the script's words estimated at `[narration]`'s rate, keeping the card
    /// breaks of the words already there. Nil where there is nothing to write: no `[narration]`, a take named, no
    /// script, a script with no spoken word, a words file already the estimate, or one heard from a take, which an
    /// estimate never replaces. Liven makes these words, never the assistant, so a script it writes is narrated as
    /// soon as the scene names it. A script named but not there is refused.
    public static func estimate(scene: URL) throws -> FileWrite? {
        guard let settings = try NarrationSettings.read(scene: scene), settings.audio == nil, let path = settings.script else { return nil }
        let url = scene.deletingLastPathComponent().appendingPathComponent(path)
        guard FileManager.default.fileExists(atPath: url.path) else { throw LivenError("`narration.script` names \(path), which is not there") }
        let text = try String(contentsOf: url, encoding: .utf8)
        guard !Narration.spoken(script: text).words.isEmpty else { return nil }
        let wordsFile = FolderExport.wordsFile(for: scene)
        let present = Transcribing.present(at: wordsFile)
        if let present, !present.estimated { return nil }
        var narration = Narration.estimated(script: text, rate: settings.rate ?? Narration.defaultRate, source: path)
        if let present, !present.words.isEmpty { narration.words = Transcribing.keepingBreaks(of: present, in: narration.words) }
        guard let json = String(data: try narration.encoded(), encoding: .utf8) else { throw LivenError("the words did not encode") }
        let write = FileWrite(file: wordsFile, before: try? String(contentsOf: wordsFile, encoding: .utf8), after: json)
        return write.isEmpty ? nil : write
    }

    /// The folder beside a scene its takes are copied into.
    public static func audioFolder(for scene: URL) -> URL {
        scene.deletingLastPathComponent().appendingPathComponent("audio", isDirectory: true)
    }

    /// Where a take is copied beside a scene: `audio/` under its own name, or the first free `<name> 2` and on where
    /// another file has that name; a file with the same bytes is the take, and is used where it is.
    static func takeCopy(of take: URL, for scene: URL) -> NarrationChange.TakeCopy {
        let fm = FileManager.default
        let folder = audioFolder(for: scene)
        if take.deletingLastPathComponent().standardizedFileURL == folder.standardizedFileURL {
            return .init(from: take, to: take, copies: false)
        }
        let base = take.deletingPathExtension().lastPathComponent, ext = take.pathExtension
        var n = 1
        while true {
            let name = n == 1 ? take.lastPathComponent : "\(base) \(n)" + (ext.isEmpty ? "" : ".\(ext)")
            let to = folder.appendingPathComponent(name)
            if !fm.fileExists(atPath: to.path) { return .init(from: take, to: to, copies: true) }
            if fm.contentsEqual(atPath: take.path, andPath: to.path) { return .init(from: take, to: to, copies: false) }
            n += 1
        }
    }

    /// The narration sending `attachments` makes for the scene at `scene`, whose text is `text`: the last take and
    /// the last script attached stand in for the scene's own, and what is not attached is kept. Refused where the
    /// scene's `[narration]` does not read, a file it keeps is not there, or the take cannot be heard. `status` hears
    /// what the recognizer says while the take is heard.
    public static func change(scene: URL, text: String, attachments: [Attachment],
                              status: @escaping Transcribing.Status = { _ in },
                              hear: Transcribing.Hear = Transcribing.recognizer) async throws -> NarrationChange {
        var file = try SceneFile(text: text)
        let narration = file.value(at: "narration")
        var settings = try NarrationSettings.read(narration.map { ["narration": $0] } ?? [:]) ?? NarrationSettings()
        let folder = scene.deletingLastPathComponent()

        let attachedTake = attachments.last { $0.kind == .audio }
        let attachedScript = attachments.last { $0.kind == .text }
        guard attachedTake != nil || attachedScript != nil else { throw LivenError("nothing attached is a script or a take") }

        var copy: NarrationChange.TakeCopy?
        var take: Transcribing.Take?
        if let attachedTake {
            let made = takeCopy(of: attachedTake.url, for: scene)
            copy = made
            let name = "audio/" + made.to.lastPathComponent
            take = Transcribing.Take(file: attachedTake.url, name: name)
            settings.audio = name
        } else if let audio = settings.audio {
            let url = folder.appendingPathComponent(audio)
            guard FileManager.default.fileExists(atPath: url.path) else { throw LivenError("`narration.audio` names \(audio), which is not there") }
            take = Transcribing.Take(file: url, name: audio)
        }

        var files: [FileWrite] = []
        var script: Transcribing.Script?
        if let attachedScript {
            let words = try String(contentsOf: attachedScript.url, encoding: .utf8)
            let to = scriptFile(for: scene)
            let write = FileWrite(file: to, before: try? String(contentsOf: to, encoding: .utf8), after: words)
            if !write.isEmpty { files.append(write) }
            script = Transcribing.Script(text: words, name: to.lastPathComponent)
            settings.script = to.lastPathComponent
        } else if let path = settings.script {
            let url = folder.appendingPathComponent(path)
            guard FileManager.default.fileExists(atPath: url.path) else { throw LivenError("`narration.script` names \(path), which is not there") }
            script = Transcribing.Script(text: try String(contentsOf: url, encoding: .utf8), name: path)
        }

        let wordsFile = FolderExport.wordsFile(for: scene)
        let made = try await Transcribing.make(take: take, script: script, rate: settings.rate,
                                               present: Transcribing.present(at: wordsFile), status: status, hear: hear)
        guard let json = String(data: try made.narration.encoded(), encoding: .utf8) else { throw LivenError("the words did not encode") }
        let words = FileWrite(file: wordsFile, before: try? String(contentsOf: wordsFile, encoding: .utf8), after: json)
        if !words.isEmpty { files.append(words) }

        if narration == nil {
            var pairs: [(String, Any)] = []
            if let audio = settings.audio { pairs.append(("audio", audio)) }
            if let path = settings.script { pairs.append(("script", path)) }
            try file.set(pairs, at: "narration")
        } else {
            if let audio = settings.audio { try file.set(audio, at: "narration.audio") }
            if let path = settings.script { try file.set(path, at: "narration.script") }
        }
        let sceneChange = file.text == text ? nil : FileChange(file: scene, before: text, after: file.text)
        return NarrationChange(take: copy, files: files, wordsFile: wordsFile, scene: sceneChange, settings: settings, report: made.report)
    }
}

/// What the reply says of a narration set by a sent attachment: what the scene's narration now names, and how its
/// words were made, as markdown.
public enum NarrationReport {
    public static func text(_ change: NarrationChange) -> String {
        let names = [change.settings.audio, change.settings.script].compactMap { $0 }.map { "`\($0)`" }
        let words = change.wordsFile.lastPathComponent
        var lines = ["The narration is now \(names.joined(separator: " and ")). Wrote `\(words)`: \(change.report.first ?? "")."]
        let rest = change.report.dropFirst().map { "- " + $0.trimmingCharacters(in: .whitespaces) }
        if !rest.isEmpty { lines.append(rest.joined(separator: "\n")) }
        return lines.joined(separator: "\n\n")
    }
}
