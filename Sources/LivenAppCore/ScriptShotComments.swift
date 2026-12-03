// A script's shot comments: `<!-- shot name: note -->`, with an optional kind before the name, the user's typed way of
// asking for a shot while writing. A comment that names a shot the movie already has is an ordinary comment, read by
// nothing, so a script whose comments repeat its shots' names reads as it always did; any other is a pending shot,
// `graphic` where it says no kind. A shot lives only in the movie: Make Shot makes the pending one there and takes its
// comment out of the script, so a name and a note are never kept in two places. The shot made covers the paragraph
// after its comment: it is cued on the first spoken word after the comment and cut again at the first spoken word of
// the paragraph after that, where no cut stands already, the tail taking the divided shot's kind, as New Shot over a
// selection carves a shot. A comment that writes a length after its name, `<!-- shot graphic card +3s: note -->`,
// asks for a silent shot instead: it takes no words, and is made as New Silent Shot makes one at the comment's place,
// in the pause after the last spoken word before it, running that length. Making several at once is one change, each
// made on the movie as the one before it left it.

import Foundation
import LivenKit
import Underling

public enum ScriptShotComments {
    /// A shot comment that names no shot of the movie: what it asks for, and where it stands.
    public struct Pending: Equatable {
        /// The shot's name, as written.
        public var name: String
        /// The kind as written, nil where none is.
        public var kind: String?
        /// What the shot shows, as written after the colon, its lines joined; empty where nothing is.
        public var note: String
        /// The line the comment starts on, counted from 1.
        public var line: Int
        /// The comment, from its `<!--` through its `-->`.
        public var range: NSRange
        /// The length as written after the name, `+3s`, for a silent shot; nil where none is.
        public var length: String? = nil

        /// The kind the shot is made as: `graphic` where none is written; nil where what is written is no kind.
        public var shotKind: Shots.Kind? {
            guard let kind else { return .graphic }
            return Shots.Kind(rawValue: kind)
        }

        /// The seconds a silent shot's `length` asks for, `+3s`, `+3` or `+2.5s`; nil where no length is written or
        /// what is written is no length.
        public var seconds: Double? { length.flatMap(ScriptShotComments.seconds) }
    }

    /// A written length's seconds: a `+`, a number above 0 and an optional `s`.
    static func seconds(_ length: String) -> Double? {
        guard length.hasPrefix("+") else { return nil }
        var number = length.dropFirst()
        if number.hasSuffix("s") { number = number.dropLast() }
        guard let x = Double(number), x.isFinite, (x * 100).rounded() > 0 else { return nil }
        return x
    }

    /// Why a written length is no length.
    static func badLength(_ length: String) -> String {
        "`\(length)` is no length: a silent shot's is written after its name as `+3s`, seconds above 0"
    }

    /// A comment's text read as a shot comment: `shot`, then a name or a kind and a name, then optionally a silent
    /// shot's length, `+3s`, then optionally a colon and the note. Nil where the text is not one: it does not open
    /// with the word `shot`, or says more than two words besides the length before its colon, as prose in a comment
    /// may.
    public static func read(_ text: String) -> (kind: String?, name: String, note: String, length: String?)? {
        let body = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard body.hasPrefix("shot"), let after = body.dropFirst(4).first, after.isWhitespace else { return nil }
        let rest = body.dropFirst(4)
        let head: Substring, note: String
        if let colon = rest.firstIndex(of: ":") {
            head = rest[..<colon]
            note = rest[rest.index(after: colon)...].split(whereSeparator: \.isNewline)
                .map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }.joined(separator: " ")
        } else {
            head = rest
            note = ""
        }
        var words = head.split(whereSeparator: \.isWhitespace).map(String.init)
        let length = words.count > 1 && words[words.count - 1].hasPrefix("+") ? words.removeLast() : nil
        switch words.count {
        case 1: return (nil, words[0], note, length)
        case 2: return (words[0], words[1], note, length)
        default: return nil
        }
    }

    /// The script's pending shots in order: each shot comment that names none of `shots`.
    public static func pending(in script: String, shots: Set<String>) -> [Pending] {
        let comments = Narration.comments(script: script)
        let ranges = Narration.scriptPlaces(script: script).comments
        return zip(comments, ranges).compactMap { comment, range in
            guard let read = read(comment.text), !shots.contains(read.name) else { return nil }
            return Pending(name: read.name, kind: read.kind, note: read.note, line: comment.line, range: range, length: read.length)
        }
    }

    /// The pending shot whose comment holds `caret`, its `<!--` and `-->` included.
    public static func pending(at caret: Int, in pending: [Pending]) -> Pending? {
        pending.first { caret >= $0.range.location && caret <= NSMaxRange($0.range) }
    }

    /// The script's text a pending shot is made over: from the first spoken word after its comment through the last
    /// before the next paragraph's first, or through the last word. Nil where no spoken word follows the comment.
    public static func stretch(of pending: Pending, script: String, places: Narration.ScriptPlaces) -> NSRange? {
        let words = places.words.map(\.range)
        guard let first = words.firstIndex(where: { $0.location >= NSMaxRange(pending.range) }) else { return nil }
        let pulls = ScriptSnap.pulls(text: script, words: words)
        let next = pulls.indices.first { $0 > first && pulls[$0] == .paragraph } ?? words.count
        return NSRange(location: words[first].location, length: NSMaxRange(words[next - 1]) - words[first].location)
    }

    /// What Make Shot and Make All Shots from Comments did: the change to write, the shots made, and each pending
    /// shot refused with why.
    public struct Made {
        public var change: ScriptChange
        public var made: [String]
        public var refused: [(name: String, why: String)]
    }

    /// The pending shots made in the movie and their comments taken out of the script, as one change named `name`:
    /// each made as `edit` says, the last first, on the movie as the one after it left it, its shots read again by
    /// `read`. A pending shot that cannot be made is left in the script and named among the refused; where none can be, the
    /// first refusal is the answer. `words` is the narration as it stands and `lane` its words on the Score.
    public static func make(_ pending: [Pending], name: String, scene: URL, sceneText: String, scriptFile: URL, script: String,
                            words: Narration?, lane: NarrationLane?, rate: Double?,
                            read: (String) -> Shots?) -> Result<Made, Placing.Refusal> {
        guard !pending.isEmpty else { return .failure(Placing.Refusal(message: "The script asks for no shot that the movie lacks")) }
        guard var file = try? SceneFile(text: sceneText) else {
            return .failure(Placing.Refusal(message: "The movie does not read, so no shot can be made in it"))
        }
        let places = Narration.scriptPlaces(script: script)
        let hasWords = !(words?.words.isEmpty ?? true)
        var shots = read(sceneText)
        var made: [(name: String, range: NSRange)] = []
        var refused: [(name: String, why: String)] = []
        // Last first, so each paragraph's own shot is cut before the shot above it would cut a tail there.
        for shot in pending.sorted(by: { $0.range.location > $1.range.location }) {
            let place = ScriptPlace(places: places, words: words, shots: shots)
            switch edit(shot, script: script, place: place, lane: lane, hasWords: hasWords, in: file) {
            case .failure(let refusal):
                refused.append((shot.name, refusal.message))
            case .success(let edit):
                do {
                    var staged = file
                    try edit.make(&staged)
                    file = staged
                    shots = read(file.text)
                    made.append((shot.name, shot.range))
                } catch {
                    refused.append((shot.name, "\(error)"))
                }
            }
        }
        guard !made.isEmpty else { return .failure(Placing.Refusal(message: refused.first.map { "`\($0.name)`: \($0.why)" } ?? "")) }
        made.reverse()
        refused.reverse()
        let after = removing(made.map(\.range), from: script)
        do {
            var change = try ScriptEditing.change(scene: scene, sceneText: file.text, scriptFile: scriptFile, before: script, after: after,
                                                  present: words, rate: rate)
            change = ScriptChange(script: change.script, words: change.words,
                                  scene: FileChange(file: scene, before: sceneText, after: change.scene?.after ?? file.text))
            change.name = name
            return .success(Made(change: change, made: made.map(\.name), refused: refused))
        } catch {
            return .failure(Placing.Refusal(message: "\(error)"))
        }
    }

    /// The edit that makes one pending shot: New Shot over its stretch, then the shot carved there named, given its
    /// kind and its note.
    static func edit(_ pending: Pending, script: String, place: ScriptPlace, lane: NarrationLane?, hasWords: Bool,
                     in file: SceneFile) -> Result<Edit, Placing.Refusal> {
        guard let kind = pending.shotKind else {
            let kinds = Shots.Kind.allCases.map { "`\($0.rawValue)`" }.joined(separator: ", ")
            return .failure(Placing.Refusal(message: "`\(pending.kind ?? "")` is no kind of shot: a shot is \(kinds)"))
        }
        if let refusal = ShotsEditing.refusal(ofName: pending.name, in: file) { return .failure(refusal) }
        if let length = pending.length {
            guard let seconds = pending.seconds else { return .failure(Placing.Refusal(message: badLength(length))) }
            return silent(pending, kind: kind, seconds: seconds, place: place, lane: lane, in: file)
        }
        guard let stretch = stretch(of: pending, script: script, places: place.places) else {
            return .failure(Placing.Refusal(message: "No spoken word follows the comment for the shot to start on"))
        }
        let carved = ScriptHeads.newShot(over: stretch, place: place, lane: lane, hasWords: hasWords, in: file)
        guard case .success(let new) = carved else {
            if case .failure(let refusal) = carved, refusal.message == ScriptHeads.bothEndsCut, let holder = holder(of: stretch, place) {
                return .failure(Placing.Refusal(message: "`\(holder)` covers that paragraph already"))
            }
            return carved.map(\.edit)
        }
        return .success(Edit(makeTitle, needs: new.edit.needs) { file in
            try new.edit.make(&file)
            var name = new.name
            if name != pending.name {
                guard case .success(let renamed) = ShotsEditing.rename(name, to: pending.name, in: file) else {
                    throw LivenError("the shot could not be named `\(pending.name)`")
                }
                try renamed.edit.make(&file)
                name = renamed.name
            }
            for step in [ShotsEditing.setKind(kind, of: name, in: file), ShotsEditing.setNote(pending.note, of: name, in: file)] {
                guard case .success(let edit) = step else { continue }
                try edit.make(&file)
            }
        })
    }

    /// The edit that makes a pending silent shot: New Silent Shot at the first spoken word after its comment, in the
    /// pause after the word before, or after the last shot that holds words where no spoken word follows; then the
    /// shot made named, given its kind, its note and its length.
    static func silent(_ pending: Pending, kind: Shots.Kind, seconds: Double, place: ScriptPlace, lane: NarrationLane?,
                       in file: SceneFile) -> Result<Edit, Placing.Refusal> {
        let words = place.places.words
        let next = words.firstIndex { $0.range.location >= NSMaxRange(pending.range) }
        if next == 0 {
            return .failure(Placing.Refusal(message: "A silent shot stands after a word: put its comment after the first spoken word"))
        }
        let made: Result<(edit: Edit, name: String), Placing.Refusal>
        if let next {
            made = ScriptHeads.newSilentShot(atCharacter: words[next].range.location, place: place, lane: lane, in: file)
        } else {
            guard let shots = place.shots, lane != nil, let spoken = shots.shots.last(where: { $0.words?.isEmpty == false }) else {
                return .failure(Placing.Refusal(message: "A silent shot stands between two shots: make the movie's shots first"))
            }
            made = ShotsEditing.add(after: spoken.name, shots: shots, lane: lane, hasWords: true, in: file)
        }
        guard case .success(let new) = made else { return made.map(\.edit) }
        return .success(Edit(makeTitle, needs: new.edit.needs) { file in
            try new.edit.make(&file)
            var name = new.name
            if name != pending.name {
                guard case .success(let renamed) = ShotsEditing.rename(name, to: pending.name, in: file) else {
                    throw LivenError("the shot could not be named `\(pending.name)`")
                }
                try renamed.edit.make(&file)
                name = renamed.name
            }
            for step in [ShotsEditing.setKind(kind, of: name, in: file), ShotsEditing.setNote(pending.note, of: name, in: file),
                         ShotsEditing.setLength(seconds, of: name, in: file)] {
                guard case .success(let edit) = step else { continue }
                try edit.make(&file)
            }
        })
    }

    /// The shot that holds the first word of `stretch`.
    private static func holder(of stretch: NSRange, _ place: ScriptPlace) -> String? {
        guard let shots = place.shots, let words = ScriptHeads.narrationWords(in: stretch, place: place) else { return nil }
        return ScriptHeads.shot(holding: words.lowerBound, in: shots)?.name
    }

    // MARK: typing and checking

    /// Each pending shot that could not be made as written, on its comment's line, with why: a kind that is no kind,
    /// a name a shot cannot take in `file`, or a length that is no length.
    public static func problems(in script: String, file: SceneFile) -> [(range: NSRange, text: String)] {
        pending(in: script, shots: Set(ShotsEditing.names(in: file))).compactMap { shot in
            let why: String
            if shot.shotKind == nil {
                let kinds = Shots.Kind.allCases.map { "`\($0.rawValue)`" }.joined(separator: ", ")
                why = "`\(shot.kind ?? "")` is no kind of shot: a shot is \(kinds)"
            } else if let refusal = ShotsEditing.refusal(ofName: shot.name, in: file) {
                why = refusal.message
            } else if let length = shot.length, shot.seconds == nil {
                why = badLength(length)
            } else {
                return nil
            }
            return ScriptAnnotating.range(ofLine: shot.line, in: script).map { ($0, why) }
        }
    }

    /// The word being typed at `caret` just inside a comment's `<!--`, before anything else is written there: its range
    /// and the query it is. Nil where the caret is anywhere else.
    public static func openerToken(in text: String, caret: Int, comments: [NSRange]) -> (range: NSRange, query: String)? {
        let string = text as NSString
        guard let comment = comments.first(where: { caret >= $0.location + 4 && caret <= NSMaxRange($0) }) else { return nil }
        let before = string.substring(with: NSRange(location: comment.location + 4, length: caret - comment.location - 4))
        let typed = before.drop { $0 == " " || $0 == "\t" }
        guard typed.allSatisfy({ $0.isLetter }) else { return nil }
        let length = (String(typed) as NSString).length
        return (NSRange(location: caret - length, length: length), String(typed))
    }

    /// What a comment opens with: `shot`, a shot asked for, and `cast:`, the cast a script says.
    public static let openers = [
        UnderlingCompletionItem(name: "shot ", detail: "a shot asked for: shot [kind] name: note", section: "Comment", title: "shot"),
        UnderlingCompletionItem(name: "cast: ", detail: "the cast the script names", section: "Comment", title: "cast:"),
    ]

    /// Insert Shot Note: the frame of a shot comment put in on its own line before the caret's line, and the range of
    /// its name, which the caret selects so typing names it.
    public static func noteFrame(at caret: Int, in text: String) -> (location: Int, text: String, name: NSRange) {
        let string = text as NSString
        let line = string.lineRange(for: NSRange(location: min(caret, string.length), length: 0)).location
        let frame = "<!-- shot name: what it shows -->\n"
        return (line, frame, NSRange(location: line + 10, length: 4))
    }

    /// The shots a script's comments ask for, as the shots' prompt carries them: fixed, each written as it says.
    public static func fixedList(_ pending: [Pending]) -> String {
        "The script asks for these shots in its comments. Write each as it says, its name, kind and note as given, cued on the first words spoken after its comment, and propose the rest around them. One with a length is a silent shot: it takes no words, and is cued on the last word spoken before its comment with `edge = \"end\"` and that `length`:\n\n"
            + pending.map { shot in
                let kind = shot.kind ?? Shots.Kind.graphic.rawValue
                let silent = shot.seconds.map { ", silent, `length = \(Placing.hundredths($0))`" } ?? ""
                return "- `\(shot.name)` (\(kind)\(silent))" + (shot.note.isEmpty ? "" : ": " + shot.note)
            }.joined(separator: "\n")
    }

    /// Make Shot's title, the button's and the undo step's.
    public static let makeTitle = "Make Shot"
    /// Make All Shots from Comments' title, the Score menu's item's and the undo step's.
    public static let makeAllTitle = "Make All Shots from Comments"

    /// The script with each comment taken out: a comment alone on its line with its line, and one inside a line with
    /// one space beside it, so the words either side stay apart and no space is left doubled.
    static func removing(_ ranges: [NSRange], from script: String) -> String {
        let text = NSMutableString(string: script)
        for range in ranges.sorted(by: { $0.location > $1.location }) {
            let line = text.lineRange(for: range)
            let rest = text.substring(with: line).replacingOccurrences(of: text.substring(with: range), with: "")
            if rest.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, NSMaxRange(range) <= NSMaxRange(line) {
                text.deleteCharacters(in: line)
                continue
            }
            var cut = range
            let before = cut.location > 0 ? text.character(at: cut.location - 1) : 0
            let after = NSMaxRange(cut) < text.length ? text.character(at: NSMaxRange(cut)) : 0
            if before == 32, after == 32 || after == 10 || after == 0 { cut = NSRange(location: cut.location - 1, length: cut.length + 1) }
            text.deleteCharacters(in: cut)
        }
        return text as String
    }
}
