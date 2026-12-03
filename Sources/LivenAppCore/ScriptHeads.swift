// A movie's shots in the Script. Each shot has a head drawn above the line of its first word, at that word, and
// never as a character of the file. A shot with no words of its own, one that adds its own time, stands just before
// the head of the next shot that has words, or after the last line where none follows. A silent shot, which covers
// the pause after a word, stands there too, but as a section of its own with no text under it, the cut between
// the two shots it stands between; a drag of its head onto a word moves the pause to before that word. The heads
// keep the shots' order, so heads at one place stack as the shots run. The shots with words tile the script in
// sections: each from its first word up to the next one's, the first from the top of the text and the last to its
// end, so every line, a blank one or a comment included, stands under one head.
//
// A scene is a run of shots, and the Script shows it twice: a bracket in the gutter beside the line numbers, the
// whole height of its shots' sections with its name at its top, and a band over its first shot's head with its name
// and note. Shots before the first scene stand under no bracket and no band.
//
// The Script's places are characters, and a shot's start is a word of the narration: these are the turns between
// the two for New Shot, which splits the shot holding the caret's word on that word, and for a head dragged to
// a character, which cues the shot on the word that character stands for.

import Foundation
import LivenKit

public enum ScriptHeads {
    public struct Head: Equatable {
        /// The character of the script the head stands above.
        public var location: Int
        /// The shot as the Shots tab list shows it.
        public var row: ShotRows.Row
        /// Whether it stands where the next shot's words start, having none of its own.
        public var beforeNext: Bool
        /// Whether it is a silent shot with no words of its own: it stands where the next shot's words start, as a
        /// section of its own that holds no text.
        public var silent: Bool = false
        /// The stretch of the script its words stand on, first to last, which the Script draws as one block with
        /// the head; nil for a shot the script says none of.
        public var stretch: NSRange? = nil
        /// Its section: the text from where its head stands up to the next shot's first word, or to the text's end;
        /// empty for a silent shot, and nil for any other shot the script says none of.
        public var section: NSRange? = nil
        /// The character its head stands above: its first word's, or the text's start for the heads standing at the
        /// first shot's first word, so the first section holds whatever is written before it.
        public var standsAt: Int = 0
    }

    /// One head for each shot of the shots, in its order, at its first word's place in the script.
    public static func heads(shots: Shots, rows: [ShotRows.Row], place: ScriptPlace, textLength: Int) -> [Head] {
        let byName = Dictionary(rows.map { ($0.name, $0) }, uniquingKeysWith: { first, _ in first })
        let own: [Int?] = shots.shots.map { place.range(ofShot: $0.name)?.location }
        var heads: [Head] = shots.shots.indices.compactMap { k in
            guard let row = byName[shots.shots[k].name] else { return nil }
            if let location = own[k] {
                return Head(location: location, row: row, beforeNext: false, stretch: stretch(of: row.name, place: place))
            }
            let next = own[(k + 1)...].lazy.compactMap { $0 }.first
            if shots.shots[k].silent { return Head(location: next ?? textLength, row: row, beforeNext: false, silent: true) }
            return Head(location: next ?? textLength, row: row, beforeNext: true)
        }
        let spoken = { (head: Head) in !head.beforeNext && !head.silent }
        let first = heads.lazy.filter(spoken).map(\.location).min()
        for i in heads.indices {
            let at = heads[i].location
            heads[i].standsAt = at == first ? 0 : at
            if heads[i].silent { heads[i].section = NSRange(location: heads[i].standsAt, length: 0) }
            guard spoken(heads[i]) else { continue }
            let end = heads.lazy.filter { spoken($0) && $0.location > at }.map(\.location).min() ?? textLength
            heads[i].section = NSRange(location: heads[i].standsAt, length: max(0, end - heads[i].standsAt))
        }
        return heads
    }

    /// A scene where the Script shows it.
    public struct SceneMark: Equatable {
        public var name: String
        /// What the scene is; empty where the file writes none.
        public var note: String
        /// The shot it opens on, whose head the band stands above.
        public var firstShot: String
        /// The character the band stands above: its first shot's head's.
        public var standsAt: Int
        /// The stretch of the script its shots' sections cover, first to last, which the gutter's bracket runs beside;
        /// nil where none of its shots has words in the script.
        public var range: NSRange?

        public init(name: String, note: String, firstShot: String, standsAt: Int, range: NSRange?) {
            self.name = name
            self.note = note
            self.firstShot = firstShot
            self.standsAt = standsAt
            self.range = range
        }
    }

    /// Each scene of the shots where the Script shows it, in shot order, from the heads laid for them; a scene whose
    /// first shot has no head is left out.
    public static func scenes(of shots: Shots, heads: [Head]) -> [SceneMark] {
        let byName = Dictionary(heads.map { ($0.row.name, $0) }, uniquingKeysWith: { first, _ in first })
        return shots.scenes.compactMap { scene in
            let names = shots.shots[scene.shots].map(\.name)
            guard let first = names.first.flatMap({ byName[$0] }) else { return nil }
            let sections = names.compactMap { byName[$0]?.section }.filter { $0.length > 0 }
            let range = sections.dropFirst().reduce(sections.first) { whole, next in whole.map { NSUnionRange($0, next) } }
            return SceneMark(name: scene.name, note: scene.note ?? "", firstShot: first.row.name, standsAt: first.standsAt, range: range)
        }
    }

    /// The narration word a character of the script stands for: its spoken word's, or the next spoken word's.
    public static func narrationWord(atCharacter character: Int, place: ScriptPlace) -> Int? {
        place.scriptWord(atCaret: character).flatMap(place.narrationWord(ofScriptWord:))
    }

    /// The shot whose words hold narration word `word`.
    public static func shot(holding word: Int, in shots: Shots) -> Shots.Shot? {
        shots.shots.first { $0.words?.contains(word) ?? false }
    }

    /// New Shot in a movie with shots: the shot holding the caret's word split on that word, the new shot cued there. Refused where
    /// the caret stands for no word, or for a shot's first word, which a shot starts on already.
    public static func split(atCharacter character: Int, place: ScriptPlace, lane: NarrationLane?,
                             in file: SceneFile) -> Result<(edit: Edit, name: String), Placing.Refusal> {
        guard let lane, let shots = place.shots else {
            return .failure(Placing.Refusal(message: "A shot is made at a word of the script, and this movie has no words yet"))
        }
        guard let word = narrationWord(atCharacter: character, place: place), let shot = shot(holding: word, in: shots) else {
            return .failure(Placing.Refusal(message: "Put the caret on a word of the script that a shot holds"))
        }
        if word == shot.words?.first {
            return .failure(Placing.Refusal(message: "`\(shot.name)` starts on that word already"))
        }
        return ShotsEditing.split(shot.name, atWord: word, lane: lane, start: shot.start, in: file)
    }

    /// New Shot in the Script, at the caret: in a movie with shots, `split`; in a movie with no shots, the first, made as Add
    /// Shot makes it and running from 0, and where the caret stands for a word past the narration's first a second cut
    /// there, which is the one answered. One undo step either way. `hasWords` says the movie has narration words, as
    /// Add Shot reads it.
    public static func newShot(atCharacter character: Int, place: ScriptPlace, lane: NarrationLane?, hasWords: Bool,
                               in file: SceneFile) -> Result<(edit: Edit, name: String), Placing.Refusal> {
        let named = { (made: (edit: Edit, name: String)) in
            (edit: Edit(NewShot.title, needs: made.edit.needs, make: made.edit.make), name: made.name)
        }
        guard ShotsEditing.names(in: file).isEmpty else {
            return split(atCharacter: character, place: place, lane: lane, in: file).map(named)
        }
        let added = ShotsEditing.add(after: nil, shots: nil, lane: nil, hasWords: hasWords, in: file)
        guard case .success(let first) = added else { return added.map(named) }
        guard let lane, let word = narrationWord(atCharacter: character, place: place), word > 0 else { return .success(named(first)) }
        var staged = file
        do { try first.edit.make(&staged) } catch { return .success(named(first)) }
        switch ShotsEditing.split(first.name, atWord: word, lane: lane, start: 0, in: staged) {
        case .failure:
            // A word with nothing a cue can quote: the first shot alone.
            return .success(named(first))
        case .success(let second):
            let edit = Edit(NewShot.title, needs: first.edit.needs) { file in
                try first.edit.make(&file)
                try second.edit.make(&file)
            }
            return .success((edit, second.name))
        }
    }

    /// The narration words a selection of the script holds: from its first spoken word through its last. Nil where
    /// it holds none.
    public static func narrationWords(in selection: NSRange, place: ScriptPlace) -> ClosedRange<Int>? {
        let end = NSMaxRange(selection)
        let held = place.places.words.indices.filter { i in
            let range = place.places.words[i].range
            return range.location < end && NSMaxRange(range) > selection.location
        }.compactMap(place.narrationWord(ofScriptWord:))
        guard let first = held.min(), let last = held.max() else { return nil }
        return first...last
    }

    /// New Shot over a selection: a shot of exactly the words selected, cut at the selection's first spoken word and
    /// at the first spoken word after its last, as one undo step. A cut that stands at either end already is not
    /// made again, and cuts inside the selection stay. The shot carved out is `graphic` where the shot it divides is
    /// `camera` and otherwise takes that shot's kind; the tail after it always takes the divided shot's kind. In a
    /// movie with no shots the first is made, as New Shot at a caret makes it, and carved from. A collapsed selection
    /// is New Shot at the caret. Answers with the carved shot's name, the one to name.
    public static func newShot(over selection: NSRange, place: ScriptPlace, lane: NarrationLane?, hasWords: Bool,
                               in file: SceneFile) -> Result<(edit: Edit, name: String), Placing.Refusal> {
        guard selection.length > 0 else {
            return newShot(atCharacter: selection.location, place: place, lane: lane, hasWords: hasWords, in: file)
        }
        guard let lane, !lane.words.isEmpty else {
            return .failure(Placing.Refusal(message: "A shot is made of words of the script, and this movie has no words yet"))
        }
        guard let words = narrationWords(in: selection, place: place) else {
            return .failure(Placing.Refusal(message: "Select words of the script that are spoken to make a shot of them"))
        }
        // The shots as their words run: the shots', or in a movie with none the first, made here.
        var staged = file
        var steps: [Edit] = []
        var spans: [(name: String, words: Range<Int>, kind: String, start: Double)]
        if ShotsEditing.names(in: file).isEmpty {
            guard case .success(let first) = ShotsEditing.add(after: nil, shots: nil, lane: nil, hasWords: hasWords, in: file) else {
                return .failure(Placing.Refusal(message: "The first shot could not be made"))
            }
            do { try first.edit.make(&staged) } catch { return .failure(Placing.Refusal(message: "\(error)")) }
            steps.append(first.edit)
            let kind = (staged.value(at: ShotsEditing.address(first.name) + "kind") as? String) ?? Shots.Kind.camera.rawValue
            spans = [(first.name, 0..<lane.words.count, kind, 0)]
        } else {
            guard let shots = place.shots else {
                return .failure(Placing.Refusal(message: "A shot is made where the movie's shots read"))
            }
            spans = shots.shots.compactMap { shot in shot.words.map { (shot.name, $0, shot.kind.rawValue, shot.start) } }
        }
        func holder(_ word: Int) -> (name: String, words: Range<Int>, kind: String, start: Double)? {
            spans.first { $0.words.contains(word) }
        }
        guard let opening = holder(words.lowerBound) else {
            return .failure(Placing.Refusal(message: "No shot holds the first word selected"))
        }
        let tail = words.upperBound + 1 < lane.words.count ? words.upperBound + 1 : nil
        let tailHolder = tail.flatMap(holder)
        let cutsStart = opening.words.lowerBound != words.lowerBound
        let cutsTail = tailHolder.map { $0.words.lowerBound != tail } ?? false
        guard cutsStart || cutsTail else {
            return .failure(Placing.Refusal(message: bothEndsCut))
        }
        var carved = opening.name
        if cutsStart {
            let split = ShotsEditing.split(opening.name, atWord: words.lowerBound, lane: lane, start: opening.start, in: staged)
            guard case .success(let made) = split else { return split }
            let kind = opening.kind == Shots.Kind.camera.rawValue ? Shots.Kind.graphic.rawValue : opening.kind
            let set = Edit("Kind") { file in try file.set(kind, at: ShotsEditing.address(made.name) + "kind") }
            do {
                try made.edit.make(&staged)
                try set.make(&staged)
            } catch { return .failure(Placing.Refusal(message: "\(error)")) }
            steps += [made.edit, set]
            carved = made.name
        }
        if cutsTail, let tail, let divided = tailHolder {
            // The tail's shot is now the carved one where the selection lies inside the shot it divided.
            let now = cutsStart && divided.name == opening.name ? (carved, lane.words[words.lowerBound].start) : (divided.name, divided.start)
            switch ShotsEditing.split(now.0, atWord: tail, lane: lane, start: now.1, in: staged) {
            case .failure(let refusal): return .failure(refusal)
            case .success(let made):
                let set = Edit("Kind") { file in try file.set(divided.kind, at: ShotsEditing.address(made.name) + "kind") }
                steps += [made.edit, set]
            }
        }
        let needs = ShotsEditing.names(in: file).map(ShotsEditing.address)
        return .success((Edit(NewShot.title, needs: needs) { file in for step in steps { try step.make(&file) } }, carved))
    }

    /// New Shot's refusal of a selection whose both ends a shot starts on already.
    static let bothEndsCut = "A shot starts at each end of the selection already"

    /// New Silent Shot in the Script, at the caret's word: between two shots, the caret on a shot's first word, it
    /// stands after the shot before, in the pause after its last word; inside a shot it splits the shot on the
    /// caret's word, the second half cued there and of the shot's kind, and stands between the halves, cued on the
    /// end of the word before. One undo step. Refused in a movie with no shots or no words, and before the first word,
    /// where no word stands before the pause. Answers with the silent shot's name, the one to name.
    public static func newSilentShot(atCharacter character: Int, place: ScriptPlace, lane: NarrationLane?,
                                     in file: SceneFile) -> Result<(edit: Edit, name: String), Placing.Refusal> {
        guard let lane, let shots = place.shots, !ShotsEditing.names(in: file).isEmpty else {
            return .failure(Placing.Refusal(message: "A silent shot stands between two shots: make the movie's shots first"))
        }
        guard let word = narrationWord(atCharacter: character, place: place), let holder = shot(holding: word, in: shots) else {
            return .failure(Placing.Refusal(message: "Put the caret on a word of the script that a shot holds"))
        }
        guard word > 0 else {
            return .failure(Placing.Refusal(message: "A silent shot stands after a word: put the caret after the first"))
        }
        if word == holder.words?.first {
            // Between two shots: after the last shot before this one that holds words, whose last word the pause follows.
            guard let i = shots.shots.firstIndex(where: { $0.name == holder.name }),
                  let spoken = shots.shots[..<i].last(where: { $0.words?.isEmpty == false }) else {
                return .failure(Placing.Refusal(message: "A silent shot stands after a word: put the caret after the first"))
            }
            return ShotsEditing.add(after: spoken.name, shots: shots, lane: lane, hasWords: true, in: file)
        }
        let halved = ShotsEditing.split(holder.name, atWord: word, lane: lane, start: holder.start, in: file)
        guard case .success(let second) = halved else { return halved }
        let pairs: [(String, Any)]
        switch ShotsEditing.silentPairs(after: word - 1, lane: lane) {
        case .failure(let refusal): return .failure(refusal)
        case .success(let made): pairs = made
        }
        var staged = file
        do { try second.edit.make(&staged) } catch { return .failure(Placing.Refusal(message: "\(error)")) }
        let name = ShotsEditing.freshName(in: staged)
        let at = ShotsEditing.address(holder.name)
        return .success((Edit(NewShot.silentTitle, needs: [at]) { file in
            try second.edit.make(&file)
            try file.insertTable(ShotsEditing.address(name), pairs: pairs, after: at)
        }, name))
    }

    /// A shot's head dropped on a character of the script: `drop` on the word that character stands for.
    public static func cue(_ shot: String, atCharacter character: Int, place: ScriptPlace, lane: NarrationLane?,
                           in file: SceneFile) -> Result<Edit, Placing.Refusal> {
        if let refusal = TimelineShots.held(shot, in: file) { return .failure(refusal) }
        guard let lane else {
            return .failure(Placing.Refusal(message: "A shot starts on a word of the script, and this movie has no words yet"))
        }
        guard let word = narrationWord(atCharacter: character, place: place) else {
            return .failure(Placing.Refusal(message: "Drop a shot's head on a word of the script"))
        }
        guard let shots = place.shots else {
            return .failure(Placing.Refusal(message: "A shot's head is dropped where the movie's shots read"))
        }
        return drop(shot, onto: word, lane: lane, shots: shots, in: file)
    }

    /// A shot's head dropped on narration word `word`: the shot starts on that word, wherever it is. Where the word is
    /// the shot's own or the last shot's before it that has words, this is a move of the cut, `TimelineShots.cue`, and a
    /// title card between the two stays before the shot. Past a neighbor, the
    /// shot's table moves in the file to follow the shot holding the word and is cued there, carrying its kind, name,
    /// note and sprites, and the words it leaves join the shot before it, as when a shot is removed. A scene that opened
    /// on the shot stays at its place in the script and opens on the shot that followed, or where that shot opens a
    /// scene already, or there is none, the scene's table goes, as on a remove. A board at seconds past the end of a
    /// shot the drop shortens is taken out, since the engine refuses it. One undo step. Refused for the first shot,
    /// which starts at 0, and on a word a shot starts on already, the first word among them.
    public static func drop(_ shot: String, onto word: Int, lane: NarrationLane, shots: Shots,
                            in file: SceneFile) -> Result<Edit, Placing.Refusal> {
        guard lane.words.indices.contains(word) else {
            return .failure(Placing.Refusal(message: "Drop a shot's head on a word a shot holds"))
        }
        if shots.shots.first(where: { $0.name == shot })?.silent == true {
            return silentDrop(shot, onto: word, lane: lane, shots: shots, in: file)
        }
        let landing: Landing
        switch self.landing(shot, onto: word, shots: shots, in: file) {
        case .failure(let refusal): return .failure(refusal)
        case .success(let found): landing = found
        }
        let shots = shots.shots
        let i = landing.index, holder = landing.holder
        let at = lane.words[word].start
        if landing.inPlace {
            // The shot that loses words: the shot itself where its cut moves later, else the one before it.
            let trims = holder.name == shot ? [(shot, shots[i].end - at)] : [(holder.name, at - holder.start)]
            return TimelineShots.cue(shot, onto: word, lane: lane, in: file).map { cue in
                Edit(cue.name, needs: cue.needs) { file in
                    try cue.make(&file)
                    try trimBoards(trims, in: &file)
                }
            }
        }
        // Past a neighbor.
        guard let quote = lane.quote(of: word) else {
            return .failure(Placing.Refusal(message: "“\(lane.words[word].text)” has no letters or digits for a shot to quote"))
        }
        let order = shots.map(\.name)
        let cue = TimelineShots.cueEdit(shot, quote: quote, in: file)
        let trims = [(holder.name, at - holder.start), (shot, holder.end - at)]
        let moved = ShotsEditing.address(shot), after = ShotsEditing.address(holder.name)
        return .success(Edit("Move Shot", needs: [moved, after]) { file in
            try leaveScenes(of: shot, order: order, index: i, in: &file)
            try file.moveTable(at: moved, after: after)
            try cue.make(&file)
            try trimBoards(trims, in: &file)
        })
    }

    /// A silent shot's head dropped on narration word `word`: the pause it covers moves to before that word, its cue
    /// rewritten to the end of the word before, `edge = "end"` and its `length` kept. Where `word` starts a shot, the
    /// silent shot stands after the shot holding the word before; inside a shot, that shot is split on `word`, as New
    /// Silent Shot splits it, and the silent shot stands between the halves. Its table moves to follow the shot whose
    /// word the pause follows, carrying its kind, name, note and sprites, and a scene that opened on it is left as a
    /// moved shot leaves one. One undo step. Refused on the first word, where no word stands before the pause, on the
    /// pause it covers already, and on a pause another silent shot covers.
    static func silentDrop(_ shot: String, onto word: Int, lane: NarrationLane, shots movie: Shots,
                           in file: SceneFile) -> Result<Edit, Placing.Refusal> {
        if let refusal = TimelineShots.held(shot, in: file) { return .failure(refusal) }
        let shots = movie.shots
        guard let i = shots.firstIndex(where: { $0.name == shot }) else {
            return .failure(Placing.Refusal(message: "The file has no shot `\(shot)`"))
        }
        guard word > 0 else {
            return .failure(Placing.Refusal(message: "A silent shot stands after a word: drop it after the first"))
        }
        guard let holder = self.shot(holding: word, in: movie), let spoken = self.shot(holding: word - 1, in: movie) else {
            return .failure(Placing.Refusal(message: "Drop a shot's head on a word a shot holds"))
        }
        if shots[i].pauseAfter == word - 1 {
            return .failure(Placing.Refusal(message: "`\(shot)` stands before that word already"))
        }
        let splits = holder.words?.first != word
        if !splits, let k = shots.firstIndex(where: { $0.name == spoken.name }),
           let next = shots[(k + 1)...].first(where: { $0.name != shot }), next.silent {
            return .failure(Placing.Refusal(message: "The silent shot `\(next.name)` stands after `\(spoken.name)` already: set its length"))
        }
        guard let quote = lane.quote(of: word - 1) else {
            return .failure(Placing.Refusal(message: "“\(lane.words[word - 1].text)” has no letters or digits for a shot to quote"))
        }
        var halve: Edit?
        if splits {
            switch ShotsEditing.split(holder.name, atWord: word, lane: lane, start: holder.start, in: file) {
            case .failure(let refusal): return .failure(refusal)
            case .success(let made): halve = made.edit
            }
        }
        let order = shots.map(\.name)
        // It stays at its place in the file where the shot it follows is the same.
        let stays = !splits && shots[..<i].last(where: { $0.words?.isEmpty == false })?.name == spoken.name
        let cue = TimelineShots.cueEdit(shot, quote: quote, in: file)
        let moved = ShotsEditing.address(shot), after = ShotsEditing.address(spoken.name)
        return .success(Edit("Move Shot", needs: [moved, after]) { file in
            try halve?.make(&file)
            if !stays {
                try leaveScenes(of: shot, order: order, index: i, in: &file)
                try file.moveTable(at: moved, after: after)
            }
            try cue.make(&file)
            try file.set("end", at: moved + "edge")
        })
    }

    /// A scene that opened on `shot`, at `index` of the shots' `order`, as the shot leaves its place: it stays at its
    /// place and opens on the shot that followed, or where that shot opens a scene already, or there is none, the
    /// scene's table goes, as on a remove.
    private static func leaveScenes(of shot: String, order: [String], index i: Int, in file: inout SceneFile) throws {
        var opened = Set(ShotsEditing.scenes(in: file).compactMap(\.from))
        for scene in ShotsEditing.scenes(in: file) where scene.from == shot {
            let address = ShotsEditing.sceneAddress(scene.name)
            if order.indices.contains(i + 1), !opened.contains(order[i + 1]) {
                opened.insert(order[i + 1])
                try file.set(order[i + 1], at: address + "from")
            } else {
                try file.removeTable(at: address)
            }
        }
    }

    /// Where a shot's head dropped on a word lands: the shot's place among the movie's shots, the shot holding the
    /// word, and whether the drop moves only the cut, the word being the shot's own or the last shot's before it that
    /// has words.
    struct Landing {
        var index: Int
        var holder: Shots.Shot
        var inPlace: Bool
    }

    /// The landing of `shot`'s head on narration word `word`, or why it is refused: the first shot, a word no shot
    /// holds, or a word a shot starts on.
    static func landing(_ shot: String, onto word: Int, shots movie: Shots, in file: SceneFile) -> Result<Landing, Placing.Refusal> {
        if let refusal = TimelineShots.held(shot, in: file) { return .failure(refusal) }
        let shots = movie.shots
        guard let i = shots.firstIndex(where: { $0.name == shot }) else {
            return .failure(Placing.Refusal(message: "The file has no shot `\(shot)`"))
        }
        guard let holder = self.shot(holding: word, in: movie) else {
            return .failure(Placing.Refusal(message: "Drop a shot's head on a word a shot holds"))
        }
        if holder.words?.first == word {
            return .failure(Placing.Refusal(message: "`\(holder.name)` starts on that word already"))
        }
        // The shot before it that holds words: a title card or a broken shot between the two has none to cross, so a
        // drop on that shot's words moves only the cut, and the card stays before the shot.
        let before = shots[..<i].last { $0.words?.isEmpty == false }
        return .success(Landing(index: i, holder: holder, inPlace: holder.name == shot || before?.name == holder.name))
    }

    /// The narration words that change hands where `shot`'s head is dropped on word `word`, each stretch with whether
    /// the shot gains it or loses it: a cut moved earlier gains the words up to the shot's old first, one moved later
    /// loses those before the word, and a shot moved past a neighbor loses all its own words and gains the holder's
    /// from the word on. Empty where the drop is refused, and for a silent shot, which holds no words wherever it stands.
    public static func change(dropping shot: String, onto word: Int, shots: Shots,
                              in file: SceneFile) -> [(words: Range<Int>, gained: Bool)] {
        if shots.shots.first(where: { $0.name == shot })?.silent == true { return [] }
        guard case .success(let landing) = landing(shot, onto: word, shots: shots, in: file),
              let theirs = landing.holder.words else { return [] }
        let own = shots.shots[landing.index].words
        if landing.inPlace {
            if landing.holder.name == shot { return [(theirs.lowerBound..<word, false)] }
            return [(word..<(own?.lowerBound ?? theirs.upperBound), true)]
        }
        return (own.map { [($0, false)] } ?? []) + [(word..<theirs.upperBound, true)]
    }

    /// `change` as stretches of the script's text, from the first spoken word of each stretch to its last; a stretch
    /// the script says none of is left out.
    public static func change(dropping shot: String, atCharacter character: Int, place: ScriptPlace,
                              in file: SceneFile) -> [(range: NSRange, gained: Bool)] {
        guard let shots = place.shots, let word = narrationWord(atCharacter: character, place: place) else { return [] }
        return change(dropping: shot, onto: word, shots: shots, in: file).compactMap { stretch in
            textRange(of: stretch.words, place: place).map { ($0, stretch.gained) }
        }
    }

    // MARK: keys on a head

    /// The word ⌥← or ⌥→ moves `shot`'s cut to: one word earlier or later, or with `sentence` to the previous or next
    /// sentence's start (`ScriptSnap.pulls` over the script's `text`, which `place` was read from). The cut moves
    /// only between its neighbors, after the previous shot's first word and no later than the shot's own last, so a
    /// key never carries the shot past another. Nil where it cannot move: the first shot, a shot with no words, or no
    /// such word between its neighbors.
    public static func nudged(_ shot: String, forward: Bool, sentence: Bool, text: String, place: ScriptPlace) -> Int? {
        guard let shots = place.shots, let i = shots.shots.firstIndex(where: { $0.name == shot }), i > 0,
              let own = shots.shots[i].words, !own.isEmpty else { return nil }
        // The previous shot's first word, which the cut must stay after; none where no shot before has words.
        let floor = shots.shots[..<i].last { $0.words?.isEmpty == false }?.words?.lowerBound
        let allowed = { (w: Int) in w != own.lowerBound && w < own.upperBound && (floor.map { w > $0 } ?? (w >= 0)) }
        let target: Int?
        if sentence {
            let words = place.places.words.map(\.range)
            let pulls = ScriptSnap.pulls(text: text, words: words)
            let starts = words.indices.filter { pulls[$0] != .word }.compactMap(place.narrationWord(ofScriptWord:))
            target = forward ? starts.filter { $0 > own.lowerBound }.min() : starts.filter { $0 < own.lowerBound }.max()
        } else {
            target = own.lowerBound + (forward ? 1 : -1)
        }
        guard let target, allowed(target) else { return nil }
        return target
    }

    /// The head ⌃⌘↑ or ⌃⌘↓ goes to: from the head `from`, the one before or after it in the heads' order; from the
    /// text, with no head chosen, the last head standing before the caret or the first standing after it. Nil where
    /// there is none that way.
    public static func neighbor(of from: String?, caret: Int, forward: Bool, heads: [Head]) -> String? {
        if let from, let i = heads.firstIndex(where: { $0.row.name == from }) {
            let j = i + (forward ? 1 : -1)
            return heads.indices.contains(j) ? heads[j].row.name : nil
        }
        return forward ? heads.first { $0.location > caret }?.row.name : heads.last { $0.location < caret }?.row.name
    }

    /// The stretch of the script a shot's words stand on, from its first spoken word to its last; nil for a shot the
    /// script says none of.
    public static func stretch(of shot: String, place: ScriptPlace) -> NSRange? {
        guard let words = place.shots?.shots.first(where: { $0.name == shot })?.words else { return nil }
        return textRange(of: words, place: place)
    }

    /// The script's text narration words stand on, from the first of them the script says to the last.
    private static func textRange(of words: Range<Int>, place: ScriptPlace) -> NSRange? {
        let said = words.compactMap(place.scriptWord(ofNarrationWord:))
        guard let first = said.min().flatMap(place.range(ofScriptWord:)), let last = said.max().flatMap(place.range(ofScriptWord:))
        else { return nil }
        return NSRange(location: first.location, length: NSMaxRange(last) - first.location)
    }

    /// Each shot's `board` at seconds taken out where it stands past the length the shot is left with.
    private static func trimBoards(_ shots: [(name: String, length: Double)], in file: inout SceneFile) throws {
        for shot in shots {
            let at = ShotsEditing.address(shot.name) + "board"
            if let x = Placing.number(file.value(at: at)), x > shot.length - 1e-6 { try file.remove(at: at) }
        }
    }
}
