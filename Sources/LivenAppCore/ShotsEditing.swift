// What the Shots tab's edits write. Each is one `Edit`, so one undo step, on the shot's own `[shot.<name>]` table
// or on its whole section of the file: its kind, its note, a split's side and the length of a shot that adds time;
// its name, carried to everything that reads it; a shot added, removed, split at a word, and moved up or down.
//
// The shots run in the file's order and each starts on its words, so the order is not the tables' alone. Moving a
// shot exchanges two neighbors' places and leaves the starts where they stand: the tables change places and the two
// exchange their start keys, so each place keeps its start and the shot's name, kind, note and things move. The first
// shot starts at 0 and says no cue, so the shot that follows a removed first shot gives up its own. A split keeps the
// shot's things in its first half, and a new shot holds nothing.

import Foundation
import LivenKit

public enum ShotsEditing {
    /// The keys that say where a shot starts: the words it quotes, or the time it adds.
    static let startKeys = ["cue", "on", "edge", "nth", "length"]
    /// Those of them a first shot may not say.
    static let cueKeys = ["cue", "on", "edge", "nth"]
    /// The seconds a new silent shot adds.
    public static let newLength = 3

    static func address(_ shot: String) -> SceneFile.Address { SceneFile.Address([.key("shot"), .key(shot)]) }

    /// The shots' names, in the file's order.
    public static func names(in file: SceneFile) -> [String] { file.keys(at: "shot") ?? [] }

    private static func missing(_ shot: String) -> Placing.Refusal { Placing.Refusal(message: "The file has no shot `\(shot)`") }

    private static func has(_ shot: String, in file: SceneFile) -> Bool { file.value(at: address(shot)) is [String: Any] }

    /// Where the file writes a scene: `scene.<name>`.
    static func sceneAddress(_ scene: String) -> SceneFile.Address { SceneFile.Address([.key("scene"), .key(scene)]) }

    /// Each scene's name and the shot its `from` names, in the order the file writes them.
    static func scenes(in file: SceneFile) -> [(name: String, from: String?)] {
        (file.keys(at: "scene") ?? []).map { ($0, file.value(at: sceneAddress($0) + "from") as? String) }
    }

    // MARK: a shot's own keys

    /// The keys a pip's window is written with.
    static let windowKeys = ["corner", "inset", "window"]

    /// Shot Kind: the shot's `kind`, less the keys the new kind may not say: a split's `side`, an overlay's `scrim`
    /// and a pip's `corner`, `inset` and `window`. A shot that holds things is refused a kind that draws nothing,
    /// `camera` or `footage`, since its things would then be in a shot Liven draws nothing for.
    public static func setKind(_ kind: Shots.Kind, of shot: String, in file: SceneFile) -> Result<Edit, Placing.Refusal> {
        guard has(shot, in: file) else { return .failure(missing(shot)) }
        let at = address(shot)
        if !kind.drawn, file.value(at: at + "shape") != nil || file.value(at: at + "group") != nil {
            return .failure(Placing.Refusal(message: "`\(shot)` holds sprites, and a \(kind.rawValue) shot holds none: remove them first"))
        }
        return .success(Edit("Shot Kind", needs: [at]) { file in
            try file.set(kind.rawValue, at: at + "kind")
            if kind != .split, file.value(at: at + "side") != nil { try file.remove(at: at + "side") }
            if kind != .overlay, file.value(at: at + "scrim") != nil { try file.remove(at: at + "scrim") }
            if kind != .pip { for key in windowKeys where file.value(at: at + key) != nil { try file.remove(at: at + key) } }
        })
    }

    /// Shot Note: what the shot shows, taken out where nothing is typed.
    public static func setNote(_ note: String, of shot: String, in file: SceneFile) -> Result<Edit, Placing.Refusal> {
        guard has(shot, in: file) else { return .failure(missing(shot)) }
        let at = address(shot), text = note.trimmingCharacters(in: .whitespacesAndNewlines)
        return .success(Edit("Shot Note", needs: [at]) { file in
            if !text.isEmpty {
                try file.set(text, at: at + "note")
            } else if file.value(at: at + "note") != nil {
                try file.remove(at: at + "note")
            }
        })
    }

    /// Set Board Frame and Remove Board Frame: the shot's `board`, the frame its board shows, written as a marker's
    /// name or as seconds in the shot's own time to two places; nil takes the key out, and the board shows the frame
    /// Liven chooses. A camera shot's board is its card, so it has none to set.
    public static func setBoard(_ board: Shots.Board?, of shot: String, in file: SceneFile) -> Result<Edit, Placing.Refusal> {
        guard has(shot, in: file) else { return .failure(missing(shot)) }
        let at = address(shot)
        if board != nil, file.value(at: at + "kind") as? String == Shots.Kind.camera.rawValue {
            return .failure(Placing.Refusal(message: "`\(shot)` is a camera shot, whose board is its card: it has no frame to set"))
        }
        switch board {
        case .seconds(let x)? where !x.isFinite || x < 0:
            return .failure(Placing.Refusal(message: "A board frame is seconds in the shot's own time, from 0"))
        case .marker(let name)? where name.isEmpty:
            return .failure(Placing.Refusal(message: "A board frame at a marker names the marker"))
        default: break
        }
        guard board != nil || file.value(at: at + "board") != nil else {
            return .failure(Placing.Refusal(message: "`\(shot)` shows the frame Liven chooses already"))
        }
        return .success(Edit(board == nil ? "Remove Board Frame" : "Set Board Frame", needs: [at]) { file in
            switch board {
            case .marker(let name)?: try file.set(name, at: at + "board")
            case .seconds(let x)?: try file.set(Placing.hundredths(x), at: at + "board")
            case nil: try file.remove(at: at + "board")
            }
        })
    }

    /// Shot Side: a split's half, written only where it is not the one `[shots]` gives every split.
    public static func setSide(_ side: Shots.Side, of shot: String, in file: SceneFile) -> Result<Edit, Placing.Refusal> {
        guard has(shot, in: file) else { return .failure(missing(shot)) }
        let at = address(shot)
        guard file.value(at: at + "kind") as? String == Shots.Kind.split.rawValue else {
            return .failure(Placing.Refusal(message: "Only a split shot has a side"))
        }
        return .success(Edit("Shot Side", needs: [at]) { file in
            let given = (file.value(at: "shots.side") as? String).flatMap(Shots.Side.init(rawValue:)) ?? .right
            if side != given {
                try file.set(side.rawValue, at: at + "side")
            } else if file.value(at: at + "side") != nil {
                try file.remove(at: at + "side")
            }
        })
    }

    /// Shot Length: the seconds a shot adds, to two places, for a shot that writes a `length`, a silent shot's in
    /// place beside its cue. Any other shot runs from its words to the next shot's, which is not a number to type.
    public static func setLength(_ seconds: Double, of shot: String, in file: SceneFile) -> Result<Edit, Placing.Refusal> {
        guard has(shot, in: file) else { return .failure(missing(shot)) }
        let at = address(shot)
        guard file.value(at: at + "length") != nil else {
            return .failure(Placing.Refusal(message: "`\(shot)` runs from its words to the next shot's: drag its marker on the Score"))
        }
        guard seconds.isFinite, (seconds * 100).rounded() > 0 else {
            return .failure(Placing.Refusal(message: "A shot's length is seconds above 0"))
        }
        return .success(Edit("Shot Length", needs: [at]) { file in
            try file.set(Placing.hundredths(seconds), at: at + "length")
        })
    }

    // MARK: a pip's window and an overlay's scrim

    /// A number as the file holds it, an integer or not.
    static func number(_ value: Any?) -> Double? {
        if let d = value as? Double { return d }
        if let i = value as? Int { return Double(i) }
        return nil
    }

    /// The window `[shots]` gives every pip: its keys over the standard one.
    static func givenPiP(in file: SceneFile) -> Shots.PiP {
        var pip = Shots.PiP.standard
        if let c = (file.value(at: "shots.corner") as? String).flatMap(Shots.Corner.init(rawValue:)) { pip.corner = c }
        if let i = number(file.value(at: "shots.inset")) { pip.inset = i }
        if let w = (file.value(at: "shots.window") as? String).flatMap(Shots.Window.init(rawValue:)) { pip.window = w }
        return pip
    }

    /// The scrim's opacity `[shots]` gives every overlay.
    static func givenOpacity(in file: SceneFile) -> Double {
        number(file.value(at: "shots.scrim.opacity")) ?? 0.5
    }

    /// Why `shot` is refused an edit only a `kind` shot takes, or nil where it is one.
    private static func refusal(_ shot: String, in file: SceneFile, unless kind: Shots.Kind, says: String) -> Placing.Refusal? {
        guard has(shot, in: file) else { return missing(shot) }
        return file.value(at: address(shot) + "kind") as? String == kind.rawValue ? nil : Placing.Refusal(message: says)
    }

    /// `value` written at `at`, or taken out where it is what the video gives (`given`).
    private static func write(_ value: Any, given: Bool, at: SceneFile.Address, in file: inout SceneFile) throws {
        if !given {
            try file.set(value, at: at)
        } else if file.value(at: at) != nil {
            try file.remove(at: at)
        }
    }

    /// Shot Corner: the corner of the frame a pip's window stands in, written only where it is not `[shots]`'s.
    public static func setCorner(_ corner: Shots.Corner, of shot: String, in file: SceneFile) -> Result<Edit, Placing.Refusal> {
        if let refusal = refusal(shot, in: file, unless: .pip, says: "Only a pip shot has a window") { return .failure(refusal) }
        let at = address(shot) + "corner"
        return .success(Edit("Shot Corner", needs: [address(shot)]) { file in
            try write(corner.rawValue, given: corner == givenPiP(in: file).corner, at: at, in: &file)
        })
    }

    /// Shot Inset: a pip's window's height as a share of the frame's, 0.1 to 0.5 to two places, written only where it
    /// is not `[shots]`'s.
    public static func setInset(_ inset: Double, of shot: String, in file: SceneFile) -> Result<Edit, Placing.Refusal> {
        if let refusal = refusal(shot, in: file, unless: .pip, says: "Only a pip shot has a window") { return .failure(refusal) }
        let share = (inset * 100).rounded() / 100
        guard share.isFinite, (0.1...0.5).contains(share) else {
            return .failure(Placing.Refusal(message: "A window's inset is its height as a share of the frame's, from 0.1 to 0.5"))
        }
        let at = address(shot) + "inset"
        return .success(Edit("Shot Inset", needs: [address(shot)]) { file in
            try write(Placing.hundredths(share), given: abs(share - givenPiP(in: file).inset) < 1e-9, at: at, in: &file)
        })
    }

    /// Shot Window: a pip's window's form, a rounded rectangle or a disc, written only where it is not
    /// `[shots]`'s.
    public static func setWindow(_ window: Shots.Window, of shot: String, in file: SceneFile) -> Result<Edit, Placing.Refusal> {
        if let refusal = refusal(shot, in: file, unless: .pip, says: "Only a pip shot has a window") { return .failure(refusal) }
        let at = address(shot) + "window"
        return .success(Edit("Shot Window", needs: [address(shot)]) { file in
            try write(window.rawValue, given: window == givenPiP(in: file).window, at: at, in: &file)
        })
    }

    /// Shot Scrim: an overlay's scrim's opacity, 0 to 1 to two places, written only where it is not `[shots]`'s;
    /// a scrim table left with nothing in it is taken out. A lower third is an overlay at 0.
    public static func setScrim(opacity: Double, of shot: String, in file: SceneFile) -> Result<Edit, Placing.Refusal> {
        if let refusal = refusal(shot, in: file, unless: .overlay, says: "Only an overlay shot has a scrim") { return .failure(refusal) }
        let value = (opacity * 100).rounded() / 100
        guard value.isFinite, (0...1).contains(value) else {
            return .failure(Placing.Refusal(message: "A scrim's opacity is a number from 0 to 1"))
        }
        let scrim = address(shot) + "scrim"
        return .success(Edit("Shot Scrim", needs: [address(shot)]) { file in
            let given = abs(value - givenOpacity(in: file)) < 1e-9
            if file.value(at: scrim) == nil {
                if !given { try file.set(["opacity": Placing.hundredths(value)], at: scrim) }
                return
            }
            try write(Placing.hundredths(value), given: given, at: scrim + "opacity", in: &file)
            if (file.value(at: scrim) as? [String: Any])?.isEmpty == true { try file.remove(at: scrim) }
        })
    }

    // MARK: names

    /// Why `name` cannot name a shot, or nil: it is empty, holds something other than letters, digits, `_` and `-`,
    /// is `cut`, which is a shot's end inside it, or is another shot's or a marker's.
    public static func refusal(ofName name: String, in file: SceneFile, renaming old: String? = nil) -> Placing.Refusal? {
        if name.isEmpty { return Placing.Refusal(message: "A shot needs a name") }
        if !name.allSatisfy({ $0.isLetter || $0.isNumber || $0 == "_" || $0 == "-" }) {
            return Placing.Refusal(message: "A shot's name is letters, digits, `_` and `-`")
        }
        if name == "cut" { return Placing.Refusal(message: "`cut` is a shot's end inside it: name the shot otherwise") }
        if name == "script" { return Placing.Refusal(message: "`script` names the script.") }
        if name != old, file.value(at: address(name)) != nil {
            return Placing.Refusal(message: "There is a shot named `\(name)` already")
        }
        if file.value(at: TimelineBeats.address(name)) != nil {
            return Placing.Refusal(message: "There is a marker named `\(name)` already, and a shot's start is a marker of its name")
        }
        if file.value(at: sceneAddress(name)) != nil {
            return Placing.Refusal(message: "There is a scene named `\(name)`, and a shot is named apart from the scenes")
        }
        return nil
    }

    /// The name a new shot is given: `shot1`, `shot2` and so on, the first that is no shot's and no marker's.
    public static func freshName(in file: SceneFile) -> String {
        var n = 1
        while file.value(at: address("shot\(n)")) != nil || file.value(at: TimelineBeats.address("shot\(n)")) != nil
            || file.value(at: sceneAddress("shot\(n)")) != nil { n += 1 }
        return "shot\(n)"
    }

    /// Rename Shot: the table's key through every header under it, and with it everything that reads the name: each
    /// time that names the shot's marker (`"old"`, `"old+0.5"`), `end` among them, and each quoted name a formula
    /// reads (`shot_length('old')`, `'old/title'`), and each scene's `from` that opens on it. A formula that reads the
    /// marker as a bare word is left, and the movie then says where it is. Answers with the name to select.
    public static func rename(_ old: String, to typed: String, in file: SceneFile) -> Result<(edit: Edit, name: String), Placing.Refusal> {
        guard has(old, in: file) else { return .failure(missing(old)) }
        let name = typed.trimmingCharacters(in: .whitespacesAndNewlines)
        if let refusal = refusal(ofName: name, in: file, renaming: old) { return .failure(refusal) }
        let edit = Edit("Rename Shot", needs: [address(old)]) { file in
            if name == old { return }
            if let refusal = refusal(ofName: name, in: file, renaming: old) { throw refusal }
            for at in TimelineBeats.times(in: file) {
                guard case .beat(let beat, let offset)? = TimelineTime(file.value(at: at)), beat == old else { continue }
                try file.set(TimelineTime.beat(name, offset: offset).written, at: at)
            }
            try Renaming.carry(old, to: name, in: &file, shots: true)
            for scene in scenes(in: file) where scene.from == old { try file.set(name, at: sceneAddress(scene.name) + "from") }
            try file.renameEverywhere(at: address(old), to: name)
        }
        return .success((edit, name))
    }

    // MARK: adding, removing, splitting

    /// New Silent Shot: a `graphic` shot of `newLength` seconds after `after`, or after the last, which stands in
    /// the pause after the last word `after` holds, cued on that word with `edge = "end"` beside its `length`, the
    /// cue the fewest words the narration says once (`NarrationLane.quote`), so it covers the pause the take holds
    /// and adds only what the pause lacks. Where no shot up to `after` holds a word, or the movie has no words
    /// (`shots` or `lane` nil), it stands before the first word and writes `length` alone. Refused after a shot that
    /// holds no words but follows one that does, and where a silent shot follows that word already, since two in
    /// one pause would stand at one time.
    ///
    /// In a file with no shots it is the first, of the kind the shoot draws by default (`camera`, or `graphic` where
    /// there is no camera): it runs to the words' end where the scene has words (`hasWords`) or writes `end`, and so
    /// says no `length`, and adds its three seconds otherwise. Answers with the name to select.
    public static func add(after: String?, shots movie: Shots?, lane: NarrationLane?, hasWords: Bool,
                           in file: SceneFile) -> Result<(edit: Edit, name: String), Placing.Refusal> {
        let shots = names(in: file)
        if let after, !shots.contains(after) { return .failure(missing(after)) }
        let name = freshName(in: file)
        guard let before = after ?? shots.last else {
            let voiceOver = file.value(at: "shots.shoot") as? String == Shots.Shoot.voiceOver.rawValue
            var pairs: [(String, Any)] = [("kind", (voiceOver ? Shots.Kind.graphic : .camera).rawValue)]
            if !(hasWords || file.value(at: "end") != nil) { pairs.append(("length", newLength)) }
            let edit = Edit(NewShot.silentTitle) { file in try file.insertTable(address(name), pairs: pairs, after: nil) }
            return .success((edit, name))
        }
        var word: Int?
        if let movie, let lane, let i = movie.shots.firstIndex(where: { $0.name == before }) {
            let k = movie.shots[...i].lastIndex { $0.words?.isEmpty == false }
            if let k, let words = movie.shots[k].words {
                if movie.shots.indices.contains(k + 1), movie.shots[k + 1].silent {
                    return .failure(Placing.Refusal(message: "The silent shot `\(movie.shots[k + 1].name)` stands after `\(movie.shots[k].name)` already: set its length"))
                }
                if k != i {
                    return .failure(Placing.Refusal(message: "`\(before)` holds no words: select the shot whose words the silent shot follows"))
                }
                guard lane.words.indices.contains(words.upperBound - 1) else { return .failure(Placing.Refusal(message: "There is no word there")) }
                word = words.upperBound - 1
            }
        }
        let pairs: [(String, Any)]
        switch silentPairs(after: word, lane: lane) {
        case .failure(let refusal): return .failure(refusal)
        case .success(let made): pairs = made
        }
        let edit = Edit(NewShot.silentTitle, needs: [address(before)]) { file in
            try file.insertTable(address(name), pairs: pairs, after: address(before))
        }
        return .success((edit, name))
    }

    /// A new silent shot's keys: `graphic` and `newLength` seconds, cued on the end of narration word `word` where
    /// there is one, and `length` alone before the first word.
    static func silentPairs(after word: Int?, lane: NarrationLane?) -> Result<[(String, Any)], Placing.Refusal> {
        var pairs: [(String, Any)] = [("kind", Shots.Kind.graphic.rawValue)]
        if let word, let lane {
            guard let quote = lane.quote(of: word) else {
                return .failure(Placing.Refusal(message: "“\(lane.words[word].text)” has no letters or digits for a silent shot to follow"))
            }
            pairs.append(("cue", quote.cue))
            if let on = quote.on { pairs.append(("on", on)) }
            if let nth = quote.nth { pairs.append(("nth", nth)) }
            pairs.append(("edge", "end"))
        }
        pairs.append(("length", newLength))
        return .success(pairs)
    }

    /// How many sprites the shots named hold: their shapes.
    public static func sprites(in shots: [String], of file: SceneFile) -> Int {
        shots.reduce(0) { $0 + ((file.value(at: address($1) + "shape") as? [Any])?.count ?? 0) }
    }

    /// What Remove asks before it takes sprites with it, or nil where the shots hold none.
    public static func question(removing shots: [String], in file: SceneFile) -> String? {
        let n = sprites(in: shots, of: file)
        guard n > 0, let first = shots.first else { return nil }
        let sprites = n == 1 ? "the sprite" : "the \(n) sprites"
        return shots.count == 1 ? "Remove “\(first)” and \(sprites) in it?" : "Remove \(shots.count) shots and \(sprites) in them?"
    }

    /// Remove Shot: each shot's whole section. Where the first shot goes, the shot that is first after it gives up
    /// its cue, since the first shot starts at 0. A scene that opens on a shot removed opens on the next shot that
    /// stays, so it keeps the shots it had left; where every shot of its run goes, the scene goes too.
    public static func remove(_ shots: [String], in file: SceneFile) -> Result<Edit, Placing.Refusal> {
        guard !shots.isEmpty else { return .failure(Placing.Refusal(message: "Select a shot to remove")) }
        if let gone = shots.first(where: { !has($0, in: file) }) { return .failure(missing(gone)) }
        return .success(Edit(shots.count == 1 ? "Remove Shot" : "Remove Shots", needs: shots.map(address)) { file in
            let order = names(in: file)
            let first = order.first
            // Latest first, so a scene whose next shot opens a later scene finds it taken: its run is gone.
            var opened = Set(scenes(in: file).compactMap(\.from))
            let moving = scenes(in: file).compactMap { scene -> (name: String, at: Int)? in
                guard let from = scene.from, shots.contains(from), let i = order.firstIndex(of: from) else { return nil }
                return (scene.name, i)
            }
            for scene in moving.sorted(by: { $0.at > $1.at }) {
                if let next = order[(scene.at + 1)...].first(where: { !shots.contains($0) }), !opened.contains(next) {
                    opened.insert(next)
                    try file.set(next, at: sceneAddress(scene.name) + "from")
                } else {
                    try file.removeTable(at: sceneAddress(scene.name))
                }
            }
            for shot in shots { try file.removeTable(at: address(shot)) }
            if let first, shots.contains(first), let next = names(in: file).first {
                for key in cueKeys where file.value(at: address(next) + key) != nil { try file.remove(at: address(next) + key) }
            }
        })
    }

    /// The word a split at `time` starts its new shot on: the first of the lane that starts at or after it inside
    /// `shot`. Refused where no word of the shot starts there, and where that word is the shot's first, since the
    /// shot starts on it already.
    public static func word(at time: Double, in shot: Shots.Shot, lane: NarrationLane?) -> Result<Int, Placing.Refusal> {
        guard let lane else {
            return .failure(Placing.Refusal(message: "A shot is split at a word of the Sound channel, and this movie has no words yet"))
        }
        let inside = lane.words.indices.filter { lane.words[$0].start >= shot.start - 1e-9 && lane.words[$0].start < shot.end - 1e-9 }
        guard let word = inside.first(where: { lane.words[$0].start >= time - 1e-9 }) else {
            return .failure(Placing.Refusal(message: "No word of `\(shot.name)` starts at or after the playhead"))
        }
        if word == inside.first {
            return .failure(Placing.Refusal(message: "`\(shot.name)` starts on that word: move the playhead later in the shot"))
        }
        return .success(word)
    }

    /// Split Shot: a new shot after `shot`, of its kind, cued on word `word` of the lane and holding nothing; the
    /// shot's things stay in its first half. Its `board` stays with it, but for a board at seconds at or past the cut
    /// in a shot starting at `start`, which goes with the half it shows, rebased to the new shot's own time; a board at
    /// a marker stays as written, since a marker past the cut is only a note. Answers with the name to select.
    public static func split(_ shot: String, atWord word: Int, lane: NarrationLane, start: Double? = nil,
                             in file: SceneFile) -> Result<(edit: Edit, name: String), Placing.Refusal> {
        guard has(shot, in: file) else { return .failure(missing(shot)) }
        guard lane.words.indices.contains(word) else { return .failure(Placing.Refusal(message: "There is no word there")) }
        guard let quote = lane.quote(of: word) else {
            return .failure(Placing.Refusal(message: "“\(lane.words[word].text)” has no letters or digits for a shot to quote"))
        }
        let name = freshName(in: file)
        let kind = (file.value(at: address(shot) + "kind") as? String) ?? Shots.Kind.graphic.rawValue
        var pairs: [(String, Any)] = [("kind", kind), ("cue", quote.cue)]
        if let on = quote.on { pairs.append(("on", on)) }
        if let nth = quote.nth { pairs.append(("nth", nth)) }
        let board = Placing.number(file.value(at: address(shot) + "board"))
        let cut = start.map { lane.words[word].start - $0 }
        var carried: Double?
        if let x = board, let cut, x >= cut - 1e-9 { carried = StoryboardPin.written(x - cut, length: .greatestFiniteMagnitude / 1000) }
        if let carried { pairs.append(("board", Placing.hundredths(carried))) }
        let edit = Edit("Split Shot", needs: [address(shot)]) { file in
            try file.insertTable(address(name), pairs: pairs, after: address(shot))
            if carried != nil { try file.remove(at: address(shot) + "board") }
        }
        return .success((edit, name))
    }

    // MARK: moving

    /// Whether the shots named can move by `by` places, -1 up or 1 down: there are some, and none of them is at that
    /// end of the list.
    public static func canMove(_ shots: [String], by: Int, in file: SceneFile) -> Bool {
        let order = names(in: file)
        guard !shots.isEmpty, let edge = by < 0 ? order.first : order.last else { return false }
        return shots.allSatisfy(order.contains) && !shots.contains(edge)
    }

    /// Move Shot Up, Move Shot Down: each shot named changes places with its neighbor, `by` -1 up or 1 down, and the
    /// two exchange their start keys, so each place keeps its start. Several move together, each past the same
    /// neighbor.
    public static func move(_ shots: [String], by: Int, in file: SceneFile) -> Result<Edit, Placing.Refusal> {
        let up = by < 0
        guard canMove(shots, by: by, in: file) else {
            if let gone = shots.first(where: { !has($0, in: file) }) { return .failure(missing(gone)) }
            return .failure(Placing.Refusal(message: up ? "The first shot cannot move up" : "The last shot cannot move down"))
        }
        return .success(Edit(up ? "Move Shot Up" : "Move Shot Down", needs: shots.map(address)) { file in
            // In the list's order going up and against it going down, so each of a run moves past the same neighbor.
            let order = names(in: file)
            let moving = order.filter(shots.contains)
            for shot in up ? moving : moving.reversed() {
                let now = names(in: file)
                guard let i = now.firstIndex(of: shot), now.indices.contains(i + (up ? -1 : 1)) else { continue }
                try exchange(shot, with: now[i + (up ? -1 : 1)], before: up, in: &file)
            }
        })
    }

    /// Move Shot: a shot taken to place `place` among the shots, from 0, past each shot between in turn as Move Shot
    /// Up and Down take it past one, so every place keeps its start; one undo step however far it goes. Refused
    /// where it stands there already.
    public static func move(_ shot: String, to place: Int, in file: SceneFile) -> Result<Edit, Placing.Refusal> {
        let order = names(in: file)
        guard let from = order.firstIndex(of: shot) else { return .failure(missing(shot)) }
        let to = min(max(place, 0), order.count - 1)
        guard to != from else { return .failure(Placing.Refusal(message: "`\(shot)` stands there already")) }
        return .success(Edit("Move Shot", needs: [address(shot)]) { file in
            let up = to < from
            for _ in 0..<abs(to - from) {
                let now = names(in: file)
                guard let i = now.firstIndex(of: shot), now.indices.contains(i + (up ? -1 : 1)) else { break }
                try exchange(shot, with: now[i + (up ? -1 : 1)], before: up, in: &file)
            }
        })
    }

    /// `shot` moved before or after its neighbor `other`, and the two shots' start keys exchanged.
    private static func exchange(_ shot: String, with other: String, before: Bool, in file: inout SceneFile) throws {
        let a = address(shot), b = address(other)
        let mine = startKeys.map { file.value(at: a + $0) }, theirs = startKeys.map { file.value(at: b + $0) }
        if before { try file.moveTable(at: a, before: b) } else { try file.moveTable(at: a, after: b) }
        for (i, key) in startKeys.enumerated() {
            for (at, had, takes) in [(a, mine[i], theirs[i]), (b, theirs[i], mine[i])] {
                if let takes {
                    try file.set(takes, at: at + key)
                } else if had != nil {
                    try file.remove(at: at + key)
                }
            }
        }
    }
}
