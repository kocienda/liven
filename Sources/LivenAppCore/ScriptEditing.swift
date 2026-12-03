// The script written in the Script: what one commit of typing changes. The script file is written from the text the
// Script last committed to the text it holds now, and the narration's words follow it where the app made them: words
// missing or estimated are estimated again from the new text, keeping the card breaks of the words already there.
// Words heard from a take keep their times where the script did not change, and each rewritten stretch is timed between
// its heard neighbors and marked as wanting the take again.
//
// The scene follows too. Each cued shot and each beat that quotes the narration stays on the word it landed on, the
// word carried through the edit by the spoken words the two texts share at their start and at their end; one whose
// quote no longer lands there is quoted again from the new words. A shot whose words the edit took out entirely is
// removed, as Remove Shot removes it, with the question Remove Shot asks where it holds sprites. Making a change
// writes nothing; the document writes it, and its undo writes every file back, as one step.

import Foundation
import LivenKit
import Underling

/// One commit of the Script's typing: the files it writes, each from the text it was made against.
public struct ScriptChange: Equatable {
    /// The undo step's name: what the Script calls the change, Typing unless it was a paste, a cut, a delete, a drag or a
    /// command.
    public var name = "Typing"
    /// The script file, before → after.
    public let script: FileWrite
    /// The words file, where it changes.
    public let words: FileWrite?
    /// The scene, where a cue is quoted again or an emptied shot removed.
    public let scene: FileChange?
    /// The shots the edit left with no words, which the scene change removes.
    public let removed: [String]
    /// What to ask before removing them, where they hold sprites.
    public let question: String?

    public init(script: FileWrite, words: FileWrite?, scene: FileChange? = nil, removed: [String] = [], question: String? = nil) {
        self.script = script
        self.words = words
        self.scene = scene
        self.removed = removed
        self.question = question
    }

    /// The change undone: every file written back.
    public var reversed: ScriptChange {
        var reversed = ScriptChange(script: script.reversed, words: words?.reversed, scene: scene?.reversed, removed: removed,
                                    question: question)
        reversed.name = name
        return reversed
    }

    /// Refused unless every file still holds its `before`.
    public func check() throws {
        for write in [script] + (words.map { [$0] } ?? []) {
            let now = try? String(contentsOf: write.file, encoding: .utf8)
            guard now == write.before else { throw LivenError("\(write.file.lastPathComponent) changed since it was read; nothing was changed") }
        }
        try scene?.check()
    }

    /// Every file written, once each is checked; a file that cannot be written puts back those already written. The
    /// document writes the scene through its own edit path, after `writeFiles`.
    public func apply() throws {
        try check()
        try writeFiles()
        do {
            try scene?.write()
        } catch {
            try? reversed.writeFiles()
            throw error
        }
    }

    /// The script and the words written, the scene left alone; the script put back where the words cannot be.
    public func writeFiles() throws {
        try script.apply()
        do {
            try words?.apply()
        } catch {
            try? script.reversed.apply()
            throw error
        }
    }
}

public enum ScriptEditing {
    /// The change from `before` to `after` in the script at `scriptFile`, which the scene at `scene` narrates at
    /// `rate` words a minute; `before` is nil where there is no script file yet. `present` is the words file as it
    /// stands, nil where there is none; `sceneText` the scene's text and `shots` its shots, which follow the
    /// edit, where it has them.
    public static func change(scene: URL, sceneText: String? = nil, scriptFile: URL, before: String?, after: String,
                              present: Narration?, shots: Shots? = nil, rate: Double?) throws -> ScriptChange {
        let script = FileWrite(file: scriptFile, before: before, after: after)
        let words = try words(scene: scene, scriptFile: scriptFile, before: before, after: after, present: present, rate: rate)
        let new = try words?.after.map { try Narration.decode(Data($0.utf8)) } ?? present
        guard let sceneText, let before, let present, let new else { return ScriptChange(script: script, words: words) }
        let followed = try follow(sceneText: sceneText, before: before, after: after, old: present, new: new, shots: shots)
        let change = followed.text == sceneText ? nil : FileChange(file: scene, before: sceneText, after: followed.text)
        return ScriptChange(script: script, words: words, scene: change, removed: followed.removed, question: followed.question)
    }

    /// Start Script: `<scene>.script.md` written beside a scene whose `[narration]` names no script, and named there,
    /// `[narration]` made where the scene has none. Where the scene's words were heard from a take, the script starts
    /// as their prose in paragraphs (`TakeScript`), so the two align word for word; otherwise it starts empty. A file
    /// of that name already there is named as it stands. Undone as one: the script removed and the name taken out.
    public static func start(scene: URL, sceneText: String) throws -> ScriptChange {
        var file = try SceneFile(text: sceneText)
        let narration = file.value(at: "narration") as? [String: Any]
        guard narration?["script"] == nil else { throw LivenError("the movie's narration already names a script") }
        let scriptFile = Narrating.scriptFile(for: scene)
        let present = try? String(contentsOf: scriptFile, encoding: .utf8)
        var text = present ?? ""
        if present == nil, narration?["audio"] != nil, let words = heardWords(scene: scene) {
            text = TakeScript.text(words)
        }
        // Written beside the scene, so named by its own name: no spelling of the folder can make it whole.
        let name = scriptFile.lastPathComponent
        if narration == nil { try file.set([("script", name)], at: "narration") } else { try file.set(name, at: "narration.script") }
        var change = ScriptChange(script: FileWrite(file: scriptFile, before: present, after: text),
                                  words: nil, scene: FileChange(file: scene, before: sceneText, after: file.text))
        change.name = "Start Script"
        return change
    }

    /// The script a scene narrated by a take is owed: for a scene whose `[narration]` names a take and no script, and
    /// whose words were heard in it, Start Script's change, made from those words, named for what it does. Nil for any
    /// other scene, which keeps Start Script as its way to a script. The Script writes it the first time it shows such
    /// a scene, with no question, as one undo step.
    public static func owed(scene: URL, sceneText: String) -> ScriptChange? {
        guard let file = try? SceneFile(text: sceneText), let narration = file.value(at: "narration") as? [String: Any],
              narration["script"] == nil, narration["audio"] != nil, heardWords(scene: scene) != nil,
              var change = try? start(scene: scene, sceneText: sceneText) else { return nil }
        change.name = "Make Script from Take"
        return change
    }

    /// The scene's words where they were heard from a take and are not empty: nil for none, or for words estimated
    /// from a script.
    public static func heardWords(scene: URL) -> [Narration.Word]? {
        guard let words = Transcribing.present(at: FolderExport.wordsFile(for: scene)), !words.estimated, !words.words.isEmpty else { return nil }
        return words.words
    }

    /// Each old spoken word carried to the new list, compared as a cue compares them: a word the two share is the
    /// same word, and a word the edit changed or took out stands for the first new word of the change it is in,
    /// marked `inside`, which may be past the last. The words shared are those `Narration.pairs` gives, the start and
    /// the end the lists have in common and between them the longest run both say in order, at any length, so two
    /// changes made at once are two.
    static func carry(_ a: [String], _ b: [String]) -> [(script: Int, inside: Bool)] {
        var carried: [(script: Int, inside: Bool)] = []
        var matched = Narration.pairs(a, b).makeIterator(), next = matched.next()
        // The first new word after the last word the two lists share.
        var gap = 0
        for s in a.indices {
            if let pair = next, pair.old == s {
                carried.append((pair.new, false))
                gap = pair.new + 1
                next = matched.next()
            } else {
                carried.append((gap, true))
            }
        }
        return carried
    }

    /// The scene with each cue carried through the edit from `before` to `after`, and the shots it emptied removed.
    static func follow(sceneText: String, before: String, after: String, old: Narration, new: Narration,
                       shots: Shots?) throws -> (text: String, removed: [String], question: String?) {
        var file = try SceneFile(text: sceneText)
        let oldPlaces = Narration.scriptPlaces(script: before), newPlaces = Narration.scriptPlaces(script: after)
        let oldPlace = ScriptPlace(places: oldPlaces, words: old, shots: nil)
        let newPlace = ScriptPlace(places: newPlaces, words: new, shots: nil)
        let newCount = newPlaces.words.count
        let words = carry(oldPlaces.words.map(\.text), newPlaces.words.map(\.text))
        guard !old.words.isEmpty, !new.words.isEmpty, oldPlaces.words.count != newCount || words.contains(where: \.inside) else {
            return (sceneText, [], nil)
        }
        let oldSpoken = NarrationWords(words: old.words.map { NarrationWords.Word($0.text, $0.start, $0.end) })
        let newSpoken = NarrationWords(words: new.words.map { NarrationWords.Word($0.text, $0.start, $0.end) })
        let lane = NarrationLane(words: new.words.map { .init(text: $0.text, start: $0.start, end: $0.end, heard: $0.heard) }, ties: [], take: nil)

        // An old narration word's script word, carried through the edit.
        func carried(_ word: Int) -> (script: Int, inside: Bool)? {
            oldPlace.scriptWord(ofNarrationWord: word).flatMap { words.indices.contains($0) ? words[$0] : nil }
        }
        func narrationWord(_ script: Int) -> Int? { script < newCount ? newPlace.narrationWord(ofScriptWord: script) : nil }
        func cueTable(_ at: SceneFile.Address) -> [String: Any]? {
            (file.value(at: at) as? [String: Any])?.filter { ["cue", "on", "edge", "nth"].contains($0.key) }
        }
        // The quote of new word `word`, written where `cue` no longer lands on it.
        func requote(_ name: String, _ cue: [String: Any], onto word: Int, edit: (String, (cue: String, on: String?, nth: Int?)) -> Edit) throws {
            guard (try? newSpoken.landing(ofBeat: name, cue: cue)) != word, let quote = lane.quote(of: word) else { return }
            try edit(name, quote).make(&file)
        }

        // The shots that start on a word, each carried; one that starts inside the change is emptied where the next
        // one now starts at or before it, or where no word is left after it. A silent shot holds no words, so it is
        // carried with its word and never emptied.
        var starts: [(name: String, cue: [String: Any]?, silent: Bool, to: (script: Int, inside: Bool))] = []
        // A plain `length` shot starts on no word of its own; a silent shot starts as its word ends.
        for shot in shots?.shots ?? [] where shot.given == nil || shot.silent {
            let cue = shot.cued ? cueTable(TimelineShots.address(shot.name)) : nil
            let word = cue.flatMap { try? oldSpoken.landing(ofBeat: shot.name, cue: $0) } ?? (shot.cued ? nil : shot.words?.first)
            guard let word, var to = carried(word) else { continue }
            // A silent shot whose word the edit changed follows the last new word before the next word kept, which
            // still stands before its pause, never the change's first new word, which may be past it.
            if shot.silent, to.inside, let s = oldPlace.scriptWord(ofNarrationWord: word) {
                let kept = words[(s + 1)...].first { !$0.inside }?.script ?? newCount
                to = (max(0, kept - 1), true)
            }
            starts.append((shot.name, cue, shot.silent, to))
        }
        var removed: [String] = []
        for (k, start) in starts.enumerated() {
            let next = starts.indices.contains(k + 1) ? starts[k + 1].to.script : newCount
            if start.to.inside, !start.silent, start.to.script >= next || start.to.script >= newCount {
                removed.append(start.name)
            } else if let cue = start.cue, let word = narrationWord(start.to.script) {
                try requote(start.name, cue, onto: word) { TimelineShots.cueEdit($0, quote: $1, in: file) }
            }
        }
        // Each beat that quotes the narration, carried the same way; one inside a change that left no word after it
        // goes to the last word.
        for name in file.keys(at: "beats") ?? [] {
            guard let cue = cueTable(TimelineBeats.address(name)), cue["cue"] != nil,
                  let word = try? oldSpoken.landing(ofBeat: name, cue: cue), let to = carried(word),
                  let new = narrationWord(min(to.script, newCount - 1)) else { continue }
            try requote(name, cue, onto: new) { NarrationLane.cueEdit($0, quote: $1, in: file) }
        }
        guard !removed.isEmpty else { return (file.text, [], nil) }
        let question = ShotsEditing.question(removing: removed, in: file)
        if case .success(let edit) = ShotsEditing.remove(removed, in: file) { try edit.make(&file) }
        return (file.text, removed, question)
    }

    /// The words file `after` makes: estimated where `present` is nil or estimated, with its breaks kept; where the
    /// words are heard, `Narration.revised` from `before`, each rewritten stretch estimated between its heard
    /// neighbors and marked; nil where they would not change.
    static func words(scene: URL, scriptFile: URL, before: String?, after: String, present: Narration?, rate: Double?) throws -> FileWrite? {
        let narration: Narration
        if let present, !present.estimated {
            guard let before, !present.words.isEmpty else { return nil }
            narration = Narration.revised(present: present, before: before, after: after)
            guard narration != present else { return nil }
        } else {
            var made = Narration.estimated(script: after, rate: rate ?? Narration.defaultRate, source: source(of: scriptFile, for: scene))
            if let present, !present.words.isEmpty { made.words = Transcribing.keepingBreaks(of: present, in: made.words) }
            narration = made
        }
        guard let json = String(data: try narration.encoded(), encoding: .utf8) else { throw LivenError("the words did not encode") }
        let file = FolderExport.wordsFile(for: scene)
        let write = FileWrite(file: file, before: try? String(contentsOf: file, encoding: .utf8), after: json)
        return write.isEmpty ? nil : write
    }

    /// The script as the words file names it: its path from the scene's folder where it is under it, else whole.
    static func source(of script: URL, for scene: URL) -> String {
        let folder = scene.deletingLastPathComponent().standardizedFileURL.path + "/"
        let path = script.standardizedFileURL.path
        return path.hasPrefix(folder) ? String(path.dropFirst(folder.count)) : path
    }

    /// The script `scene` narrates, read from its `[narration]` on disk: nil where it names none or does not read.
    public static func scriptFile(for scene: URL) -> URL? {
        guard let path = (try? NarrationSettings.read(scene: scene))??.script else { return nil }
        return scene.deletingLastPathComponent().appendingPathComponent(path)
    }
}
