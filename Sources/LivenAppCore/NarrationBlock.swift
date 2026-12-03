// The narration block a script or take shows under its prompt: a live view of the words file beside the scene, never a
// copy, read again whenever the scene is. Its header names the take and its length, or says the times are estimated;
// its words are chips, a heard word in the caution tone and a word a cued beat lands on marked with the beat's name. A
// correction made in it is one write of the words file, through Underling's `Narration`, undone as one.
import Foundation
import LivenKit
import Underling

/// What a narration block shows, read from the files as they stand.
public struct NarrationBlock: Equatable {
    /// The words file's words, or nil where there is none.
    public let narration: Narration?
    /// The line over the words.
    public let header: String
    /// The take to play: the file the scene's `[narration].audio` names, where it is there and the words are not
    /// estimated. The words file's `source` is its record of where its times came from and is never read as a path.
    public let take: URL?
    /// The words as chips.
    public let chips: [UnderlingWordChip]

    /// A narration of more words than this is long: its block starts folded.
    public static let foldPast = 60
    /// How many words a folded block shows, from the first.
    public static let foldedCount = 30

    /// Whether the block folds: a transcript is no place for a whole take's words.
    public var long: Bool { chips.count > Self.foldPast }

    /// The chips a block shows: all of them, or a long narration's first words while it is folded.
    public func chips(folded: Bool) -> [UnderlingWordChip] {
        long && folded ? Array(chips.prefix(Self.foldedCount)) : chips
    }

    /// The title of the button that unfolds a long narration's words, or folds them again.
    public func foldTitle(folded: Bool) -> String {
        guard folded else { return "Show Fewer Words" }
        let count = NumberFormatter.localizedString(from: NSNumber(value: chips.count), number: .decimal)
        return "Show All \(count) Words"
    }

    /// The block for the scene at `scene`, whose text is `sceneText`: its words file read now, and the beats of its
    /// text that quote the words matched to the word each lands on. A beat whose cue does not land marks nothing.
    public static func read(scene: URL, sceneText: String?) -> NarrationBlock {
        let file = FolderExport.wordsFile(for: scene)
        guard let narration = try? Narration.load(file) else {
            let exists = FileManager.default.fileExists(atPath: file.path)
            return NarrationBlock(narration: nil, header: exists ? "\(file.lastPathComponent) does not read" : "No words yet",
                                  take: nil, chips: [])
        }
        let marks = beats(on: narration, sceneText: sceneText)
        let chips = narration.words.enumerated().map { i, w in
            UnderlingWordChip(w.text, heard: w.heard, mark: marks[i].map { $0.joined(separator: ", ") })
        }
        let folder = scene.deletingLastPathComponent()
        var take: URL?
        if !narration.estimated, let audio = audio(sceneText: sceneText) {
            let url = folder.appendingPathComponent(audio)
            if FileManager.default.fileExists(atPath: url.path) { take = url }
        }
        return NarrationBlock(narration: narration, header: header(narration), take: take, chips: chips)
    }

    /// The take the scene's `[narration].audio` names, a path from the scene's folder; nil where it names none.
    public static func audio(sceneText: String?) -> String? {
        guard let sceneText, let file = try? SceneFile(text: sceneText),
              let audio = (file.value(at: "narration") as? [String: Any])?["audio"] as? String,
              !audio.trimmingCharacters(in: .whitespaces).isEmpty else { return nil }
        return audio
    }

    /// The take's name and length, or the script's name and that its times are estimated.
    public static func header(_ narration: Narration) -> String {
        let count = narration.words.count == 1 ? "1 word" : "\(narration.words.count) words"
        if narration.estimated {
            return "\(narration.source) · \(count) · times estimated until a take is heard"
        }
        return "\(narration.source) · \(UnderlingFormat.duration(narration.duration)) · \(count)"
    }

    /// The names of the beats that land on each word, by its place, sorted.
    public static func beats(on narration: Narration, sceneText: String?) -> [Int: [String]] {
        guard let sceneText, let file = try? SceneFile(text: sceneText), let beats = file.value(at: "beats") as? [String: Any] else { return [:] }
        let words = NarrationWords(words: narration.words.map { NarrationWords.Word($0.text, $0.start, $0.end) })
        var out: [Int: [String]] = [:]
        for name in beats.keys.sorted() {
            guard let cue = beats[name] as? [String: Any], let i = try? words.landing(ofBeat: name, cue: cue) else { continue }
            out[i, default: []].append(name)
        }
        return out
    }
}

/// A correction to the words file beside a scene, as its text before and after. Making one writes nothing.
public struct NarrationCorrection: Equatable {
    public let edit: NarrationEdit
    public let write: FileWrite
    public var name: String { edit.name }

    /// The correction `edit` makes to the words file as it stands, or nil where it changes nothing.
    public static func make(_ edit: NarrationEdit, wordsFile: URL) throws -> NarrationCorrection? {
        let before = try String(contentsOf: wordsFile, encoding: .utf8)
        guard let after = try Narration.decode(Data(before.utf8)).applying(edit) else { return nil }
        guard let text = String(data: try after.encoded(), encoding: .utf8) else { throw LivenError("the words did not encode") }
        return NarrationCorrection(edit: edit, write: FileWrite(file: wordsFile, before: before, after: text))
    }

    /// Written, refused where the file changed since it was read.
    public func perform() throws { try write.apply() }

    /// Put back, refused where the file changed since it was written.
    public func undo() throws { try write.reversed.apply() }
}
