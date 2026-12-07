import CoreGraphics
import Foundation

/// A whole video written as one scene file: its `[shots]` table, what holds for every shot, and its
/// `[shot.<name>]` tables, one a shot, each a stretch of the video between two markers on the spoken words, of one
/// of six kinds. It is read once, when the scene is, and is the one shot list everything after reads: the drawing,
/// `liven shots`, `liven check`, the app and the export. A scene with no `[shot]` table has none, and never
/// enters any of this. Its shots may be grouped into scenes, `[scene.<name>]` tables, each a named run of shots.
public struct Shots: Equatable, Sendable {
    /// How the video is shot: mostly to camera, or as a voice-over, where every shot is a graphic.
    public enum Shoot: String, Sendable { case camera, voiceOver = "voice-over" }
    /// What a shot is: the speaker to camera, a full-frame drawing (`graphic`), half of each, an overlay over the
    /// speaker, a full-frame drawing with the speaker in a small window (`pip`), or film from elsewhere that Liven
    /// does not draw. Each says what fills the frame.
    public enum Kind: String, Sendable, CaseIterable { case camera, graphic, split, overlay, pip, footage }
    /// The half of the frame a split's scene takes: of the width for `left` and `right`, of the height for `top`
    /// and `bottom`.
    public enum Side: String, Sendable { case left, right, top, bottom }
    /// The corner of the frame a `pip`'s window stands in.
    public enum Corner: String, Sendable {
        case bottomRight = "bottom-right", bottomLeft = "bottom-left", topRight = "top-right", topLeft = "top-left"
    }
    /// The form of a `pip`'s window: a rectangle with rounded corners, or a circle.
    public enum Window: String, Sendable { case rect, disc }
    /// A `pip`'s window, where the editor lays the speaker: its corner, its height as a share of the frame's, and
    /// its form.
    public struct PiP: Equatable, Sendable {
        public var corner: Corner
        public var inset: Double
        public var window: Window
        public init(corner: Corner, inset: Double, window: Window) {
            self.corner = corner
            self.inset = inset
            self.window = window
        }
        public static let standard = PiP(corner: .bottomRight, inset: 0.3, window: .rect)
    }
    /// How far a `pip`'s window stands in from the frame's edges, as a share of the frame's height.
    public static let windowMargin = 0.04
    /// What an overlay lays over the camera under its content: a color, a role of the style or hex, at an opacity.
    /// The color is as written until the style is known, and then the hex it resolves to (`resolveScrims`).
    public struct Scrim: Equatable, Sendable {
        public var color: String
        public var opacity: Double
    }

    public struct Shot: Equatable, Sendable {
        /// Its place among all the shots, from 1.
        public var number: Int
        public var name: String
        public var kind: Kind
        public var note: String?
        /// A split's side, its own or the video's.
        public var side: Side?
        /// An overlay's scrim, its own merged over the video's key by key.
        public var scrim: Scrim?
        /// A `pip`'s window, its own keys over the video's.
        public var pip: PiP?
        /// Where it starts and ends, in the video's seconds.
        public var start: Double = 0
        public var end: Double = 0
        public var length: Double { end - start }
        /// Its written `length`, for a shot that adds time to the video: a plain `length` shot's whole time, or a
        /// silent shot's least time, which covers the take's pause after its word and adds what the pause lacks.
        public var given: Double?
        /// Whether its start is from a cue on the words.
        public var cued: Bool
        /// Whether it is a silent shot: cued on a word's end with a `length` of its own, so it covers the take's
        /// pause after that word and runs at least its `length`.
        public var silent: Bool { cued && given != nil }
        /// The take's pause it stands in, once timed: for a silent shot the pause it covers, from its word's end to
        /// the next word's start; for a plain `length` shot after the first, the pause before the place it adds its
        /// time; nil for any other shot, and for one with no word before that place.
        public var pause: Double?
        /// The word the pause follows, by its place in the narration; nil where `pause` is.
        public var pauseAfter: Int?
        /// The seconds it adds to the video: a plain `length` shot's whole length, a silent shot's length less the
        /// pause it covers and none where the pause is the longer, and none for any other shot.
        public var added: Double = 0
        /// The narration's words that start within it.
        public var words: Range<Int>?
        /// Up to the first eight of them, joined with spaces; empty for none.
        public var firstWords: String = ""
        /// Whether it holds any thing.
        public var holds: Bool
        /// Whether the narration is estimated and its start or end is from the words.
        public var estimated: Bool = false
        /// Why its cue lands on no word, for a shot read leniently whose words are gone: it stands where the next
        /// shot that times starts, holding no time, until it is cued again. Nil for a shot that times.
        public var broken: String?
        /// The frame its board shows, as its `board` key writes it; nil for the default the Storyboard works out.
        public var board: Board?
        /// Where the file writes it: `shot.<name>`.
        public var address: SceneFile.Address
        /// The scene it is in, by its place in `scenes`; nil for a shot before the first scene opens.
        public var scene: Int?
    }

    /// A named section of the shots, as in film: a run of shots from the shot its `from` names up to the shot
    /// before the next scene's, in shot order.
    public struct Scene: Equatable, Sendable {
        public var name: String
        public var note: String?
        /// The shot it opens on, by name.
        public var from: String
        /// Its shots, by their places in `shots`.
        public var shots: Range<Int>
        /// Where the file writes it: `scene.<name>`.
        public var address: SceneFile.Address
    }

    /// A shot's `board`: the frame its board shows, at a marker by name, so it follows the marker when the take is
    /// retimed, or at seconds in the shot's own time. One value a shot; the key is named so it can grow into a list.
    public enum Board: Equatable, Sendable {
        case marker(String)
        case seconds(Double)
    }

    public var shoot: Shoot
    public var side: Side
    public var scrim: Scrim
    public var pip: PiP = .standard
    public var about: String?
    public var shots: [Shot]
    /// Its scenes in shot order; empty for a movie with shots that writes none.
    public var scenes: [Scene] = []
    /// The video's end: the scene's `until`.
    public var end: Double = 0
    /// Whether the narration's words are estimated from a speaking rate rather than heard from a take.
    public var estimated: Bool = false
    /// Whether the scene has narration words and they were heard from a take: false for an estimate, and for a
    /// shots with no words at all, which `estimated` cannot tell from a heard one.
    public internal(set) var heard: Bool = false
    /// The time each `length` shot adds, and where in the take's time it adds it.
    var inserts: [Insert] = []
    /// Where the file writes each shape the shots lifted into the scene, by its place in the scene's `shape` list:
    /// `shot.<name>.shape[<i>]`.
    var shapePaths: [String] = []
    /// Where the file writes each group the shots lifted, by the name the scene knows it by:
    /// `shot.<name>.group.<g>`, or `shot.<name>` for the shot's own group.
    var groupPaths: [String: String] = [:]
    /// Where the file writes each diagram the shots lifted, by its place in the scene's `diagram` list:
    /// `diagram[<k>]` for the scene's own, `shot.<name>.diagram[<i>]` for a shot's.
    var diagramPaths: [String] = []

    /// A shot's inserted time: `length` seconds added at `anchor`, a time of the take, by the shot `shot`. A plain
    /// `length` shot inserts its whole length; a silent shot only what its length is longer than the pause it covers.
    struct Insert: Equatable, Sendable {
        var shot: Int
        var anchor: Double
        var length: Double
    }

    /// The shot whose stretch holds `t`: the first below 0, the last at and past the video's end.
    public func shot(at t: Double) -> Int {
        guard let k = shots.lastIndex(where: { $0.start <= t }) else { return 0 }
        return k
    }

    /// A time of the take as a time of the video: later by every `length` shot's time inserted at or before it.
    public func videoTime(take x: Double) -> Double { x + shift(x) }

    /// The frames of each shot, in the shots' order, for a video of `count` frames at `fps`. Frame `f` is shown at
    /// `f / fps` and belongs to the shot whose stretch holds that time (`shot(at:)`), so the ranges tile
    /// `0..<count`, none dropped or doubled, at the fractional rates as at the whole ones. A shot's first frame may
    /// fall a fraction of a frame after its marker; a shot shorter than a frame has none.
    public func frames(fps: Double, count: Int) -> [Range<Int>] {
        var firsts = Array(repeating: count, count: shots.count)
        for f in (0..<max(0, count)).reversed() { firsts[shot(at: Double(f) / fps)] = f }
        // A shot with no frame of its own starts where the next shot does, so every range is empty or in place.
        for i in firsts.indices.reversed() where i + 1 < firsts.count { firsts[i] = min(firsts[i], firsts[i + 1]) }
        if !firsts.isEmpty { firsts[0] = 0 }
        return firsts.indices.map { firsts[$0]..<(($0 + 1) < firsts.count ? firsts[$0 + 1] : max(0, count)) }
    }

    /// A stretch of the video a `length` shot adds, in which the take says nothing: `length` seconds from `start`
    /// of the video, inserted at `take` of the take.
    public struct Gap: Equatable, Sendable {
        public var take: Double
        public var start: Double
        public var length: Double
    }

    /// The stretches the `length` shots add, in the video's order.
    public var gaps: [Gap] {
        inserts.map { Gap(take: $0.anchor, start: $0.anchor + shift($0.anchor, before: $0.shot), length: $0.length) }
            .sorted { $0.start < $1.start }
    }

    /// A time of the video as a time of the take, the inverse of `videoTime(take:)`: nil inside a gap, where the
    /// take has no time, else earlier by every gap that has ended.
    public func takeTime(video t: Double) -> Double? {
        var out = t
        for gap in gaps {
            if t >= gap.start && t < gap.start + gap.length { return nil }
            if gap.start + gap.length <= t { out -= gap.length }
        }
        return out
    }

    /// The time inserted at or before `x` of the take, by the `length` shots before shot `before`, or by all.
    func shift(_ x: Double, before: Int? = nil) -> Double {
        inserts.filter { $0.anchor <= x && $0.shot < (before ?? Int.max) }.reduce(0) { $0 + $1.length }
    }

    /// The color a scrim is written with when none is: the style's ground's.
    static let groundColor = ""

    /// The keys of `[shots]`, and of a `[shot.<name>]` table.
    static let shotsKeys = ["shoot", "side", "scrim", "corner", "inset", "window", "about"]
    static let shotKeys = ["kind", "note", "cue", "on", "edge", "nth", "length", "side", "scrim", "corner", "inset", "window", "shape", "group", "diagram", "board", "light", "camera"]
    /// The keys of a `pip`'s window.
    static let windowKeys = ["corner", "inset", "window"]
    /// The keys of a `[scene.<name>]` table.
    static let sceneKeys = ["from", "note"]

    /// The shots a scene's values write, or nil where they write no `[shot]` table. `text` is the file's text,
    /// from which the shots' order is read: the values are dictionaries and keep none. Every refusal names the place
    /// the file writes, as `shot.numbers.side`. The shots' times are not worked out here.
    static func read(_ values: [String: Any], text: String, at url: URL) throws -> Shots? {
        guard let written = values["shot"] else {
            if values["shots"] != nil { throw LivenError("`[shots]` has no shot under it: add a `[shot.<name>]` table") }
            if values["scene"] != nil { throw LivenError("`scene` groups a movie's shots, but this movie has no `[shot.<name>]` table: a scene opens on a shot") }
            return nil
        }
        let file = Table(values, path: "")
        guard let shotTable = written as? [String: Any], !shotTable.isEmpty else {
            throw LivenError("`shot` is a table of shots, one `[shot.<name>]` table a shot")
        }

        // What holds for the whole video.
        let top = try file.table("shots") ?? Table([:], path: "shots")
        try top.only(shotsKeys)
        let shoot = try choice(top, "shoot", Shoot.self) ?? .camera
        let side = try choice(top, "side", Side.self) ?? .right
        let scrim = try readScrim(top, over: Scrim(color: groundColor, opacity: 0.5))
        let pip = try readPiP(top, over: .standard)
        let about = try top.string("about")

        // What a movie with shots may not write outside them.
        for key in ["shape", "group", "diagram"] where values[key] != nil {
            throw LivenError("\(file.here(key)) is outside every shot: in a movie with shots every thing is in a shot, so write it under a `[shot.<name>]` table, as `[[shot.<name>.\(key)]]`" + (key == "group" ? " or `[shot.<name>.group.<g>]`" : ""))
        }
        if values["clear"] != nil {
            throw LivenError("`clear` is not in a movie with shots: the ground is drawn shot by shot, so there is no one ground to clear")
        }
        if let c = try file.string("choreography"), c != "movie" {
            throw LivenError("`choreography` is \"\(c)\", but a movie with shots is always a movie: leave `choreography` out")
        }
        let beats = (values["beats"] as? [String: Any]) ?? [:]
        if beats["cut"] != nil {
            throw LivenError("`beats.cut` is a name a movie with shots keeps: inside a shot, `cut` is the shot's end. Name the marker otherwise")
        }

        let order = shotOrder(shotTable, text: text, at: url)
        let shots = Table(shotTable, path: "shot")
        var out: [Shot] = []
        for (i, name) in order.enumerated() {
            try checkName(name, beats: beats)
            guard let s = try? shots.table(name) else {
                throw LivenError("`shot.\(name)` is a shot, so a table: `[shot.\(name)]`")
            }
            try s.only(shotKeys)
            let kind: Kind
            switch (try choice(s, "kind", Kind.self), shoot) {
            case (nil, .camera):
                throw LivenError("\(s.here("kind")) is missing: a shot is \"camera\", \"graphic\", \"split\", \"overlay\", \"pip\" or \"footage\"")
            case (nil, .voiceOver): kind = .graphic
            case (let k?, .voiceOver) where k != .graphic && k != .footage:
                throw LivenError("\(s.here("kind")) is \"\(k.rawValue)\", but under `shots.shoot = \"voice-over\"` every shot is a graphic or footage: there is no camera")
            case (let k?, _): kind = k
            }
            let note = try s.string("note")
            let cueKeys = ["cue", "on", "edge", "nth"].filter { s.has($0) }
            if let first = cueKeys.first, i == 0 {
                throw LivenError("\(s.here(first)) is on the first shot, which starts at 0: it needs no cue")
            }
            var given: Double?
            if s.has("length") {
                guard let l = try s.number("length"), l > 0 else {
                    throw LivenError("\(s.here("length")) is the shot's seconds, a number above 0")
                }
                if let c = cueKeys.first {
                    // A silent shot: it starts as its word ends and covers the pause after it.
                    guard (try? s.string("edge")) == "end" else {
                        throw LivenError("\(s.here("length")) is beside \(s.here(c)): a shot that starts on its words takes no `length`, but a silent shot does, starting as a word ends, so write `edge = \"end\"` with its `cue`")
                    }
                }
                given = l
            }
            var shotSide: Side?
            if s.has("side") {
                guard kind == .split else {
                    throw LivenError("\(s.here("side")) is a split's: `shot.\(name)` is \(kind.named)")
                }
                shotSide = try choice(s, "side", Side.self)
            }
            if kind == .split { shotSide = shotSide ?? side }
            var shotScrim: Scrim?
            if s.has("scrim"), kind != .overlay {
                throw LivenError("\(s.here("scrim")) is an overlay's: `shot.\(name)` is \(kind.named)")
            }
            if kind == .overlay { shotScrim = try readScrim(s, over: scrim) }
            var shotPiP: PiP?
            if let key = windowKeys.first(where: { s.has($0) }), kind != .pip {
                throw LivenError("\(s.here(key)) is a pip's: `shot.\(name)` is \(kind.named)")
            }
            if kind == .pip { shotPiP = try readPiP(s, over: pip) }
            if !kind.drawn {
                for key in ["shape", "group", "diagram"] where s.has(key) {
                    throw LivenError("\(s.here(key)) is in a \(kind.rawValue) shot, which Liven draws nothing for: make it a \"graphic\", \"split\", \"overlay\" or \"pip\"")
                }
                if s.has("camera") {
                    throw LivenError("\(s.here("camera")) is in a \(kind.rawValue) shot, which a real camera films: leave it out")
                }
            }
            let holds = try checkThings(s)
            let board = try readBoard(s, kind: kind)
            out.append(Shot(number: i + 1, name: name, kind: kind, note: note, side: shotSide, scrim: shotScrim, pip: shotPiP, given: given, cued: !cueKeys.isEmpty, holds: holds, board: board, address: SceneFile.Address([.key("shot"), .key(name)])))
        }
        let scenes = try readScenes(values["scene"], text: text, at: url, shots: &out)
        return Shots(shoot: shoot, side: side, scrim: scrim, pip: pip, about: about, shots: out, scenes: scenes)
    }

    /// The `[scene.<name>]` tables of a movie with shots whose shots are `shots`, in shot order, each shot given the scene
    /// it is in. Refused: a scene that is not a table, a key a scene does not take, a name that is not a shot's kind
    /// of name, is `script` or is a shot's, a `from` that names no shot, and two scenes that open on one shot.
    static func readScenes(_ written: Any?, text: String, at url: URL, shots: inout [Shot]) throws -> [Scene] {
        guard let written else { return [] }
        guard let table = written as? [String: Any] else {
            throw LivenError("`scene` is a table of scenes, one `[scene.<name>]` table a scene")
        }
        let scenes = Table(table, path: "scene")
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "_-"))
        var opened: [Int: String] = [:]
        var read: [(at: Int, scene: Scene)] = []
        for name in sceneOrder(table, text: text, at: url) {
            guard !name.isEmpty, name.unicodeScalars.allSatisfy({ allowed.contains($0) }) else {
                throw LivenError("`scene.\(name)` is not a scene's name: a name is letters, digits, `_` and `-`")
            }
            if name == "script" {
                throw LivenError("`scene.script` is not a scene's name: `#script` in a prompt names the movie's script")
            }
            if shots.contains(where: { $0.name == name }) {
                throw LivenError("`scene.\(name)` and `shot.\(name)` share a name: a scene is named apart from its shots, so rename one")
            }
            guard let s = try? scenes.table(name) else {
                throw LivenError("`scene.\(name)` is a scene, so a table: `[scene.\(name)]`")
            }
            try s.only(sceneKeys)
            guard let from = try s.string("from") else {
                throw LivenError("\(s.here("from")) is missing: a scene opens on a shot, as `from = \"\(shots[0].name)\"`")
            }
            guard let at = shots.firstIndex(where: { $0.name == from }) else {
                throw LivenError("\(s.here("from")) is \"\(from)\", which names no shot")
            }
            if let other = opened[at] {
                throw LivenError("\(s.here("from")) is \"\(from)\", which `scene.\(other)` opens on too: two scenes cannot open on one shot")
            }
            opened[at] = name
            let note = try s.string("note")
            read.append((at, Scene(name: name, note: note, from: from, shots: at..<at, address: SceneFile.Address([.key("scene"), .key(name)]))))
        }
        read.sort { $0.at < $1.at }
        var out = read.map(\.scene)
        for k in out.indices {
            let first = read[k].at
            let next = k + 1 < read.count ? read[k + 1].at : shots.count
            out[k].shots = first..<next
            for i in first..<next { shots[i].scene = k }
        }
        return out
    }

    /// The scenes' names in the order the file writes them, from its text; sorted where the text cannot say. Scenes
    /// stand in their shots' order once read, so this order only says which refusal is met first.
    static func sceneOrder(_ scenes: [String: Any], text: String, at url: URL) -> [String] {
        let written: [String]?
        if url.pathExtension == "json" {
            written = JSONOrder.objectKeys(in: text, path: ["scene"])
        } else {
            written = (try? SceneFile(text: text))?.keys(at: SceneFile.Address([.key("scene")]))
        }
        guard let written, Set(written) == Set(scenes.keys) else { return scenes.keys.sorted() }
        return written
    }

    /// Whether the shots' times need the narration's words: a shot starts on its words, a `length` shot after the
    /// first adds its time where the words after it start or end, or the last shot ends with the words.
    func needsWords(_ values: [String: Any]) -> Bool {
        if shots.contains(where: \.cued) { return true }
        if shots.indices.dropFirst().contains(where: { shots[$0].given != nil }) { return true }
        return shots.last?.given == nil && values["end"] == nil
    }

    /// Works out every shot's start and end on the narration's words in the take's time, the time each `length` shot
    /// inserts, and the video's end, then writes the video's times into `values["beats"]`: each beat `cued` (already
    /// its word's time in the take) moved by the time inserted before it, and each shot's name a marker at its start.
    /// Under `lenient`, a cued shot whose cue lands on no word is carried as broken rather than refused: it adds no
    /// time, anchors nothing, and starts and ends where the next shot that times starts, or at the end.
    mutating func time(_ values: inout [String: Any], words narration: NarrationWords?, cued: [String], lenient: Bool = false) throws {
        let words = narration?.words ?? []
        let lastWordEnd = words.last?.end ?? 0
        // 1. Each cued shot's start in the take.
        var take: [Double?] = Array(repeating: nil, count: shots.count)
        let written = (values["shot"] as? [String: Any]) ?? [:]
        for (i, s) in shots.enumerated() where s.cued {
            let all = (written[s.name] as? [String: Any]) ?? [:]
            let cue = Table(all.filter { ["cue", "on", "edge", "nth"].contains($0.key) }, path: "shot.\(s.name)")
            do {
                guard let narration else {
                    throw LivenError("\(cue.here("cue")) quotes the narration, but the movie has no words: there is no \(Cues.wordsName) beside it and none was handed in (`liven transcribe` makes one)")
                }
                take[i] = try Cues.time(of: cue, in: narration)
            } catch where lenient {
                shots[i].broken = "\(error)"
            }
        }
        // 2. Where each `length` shot adds its time: the take start of the next cued shot, else the words' end. A
        // silent shot adds what its length is longer than the pause after its word, at the next word's start.
        inserts = []
        for (i, s) in shots.enumerated() {
            guard let length = s.given else { continue }
            if s.silent {
                guard let x = take[i] else { continue }
                let anchor = Self.nextWordStart(after: x, in: words) ?? lastWordEnd
                let pause = max(0, anchor - x)
                shots[i].pause = pause
                shots[i].pauseAfter = words.lastIndex { $0.end <= x + Self.sameTime }
                shots[i].added = max(0, length - pause)
                if shots[i].added > 0 { inserts.append(Insert(shot: i, anchor: anchor, length: shots[i].added)) }
                continue
            }
            let anchor = i == 0 ? 0 : ((i + 1)..<shots.count).lazy.compactMap { take[$0] }.first ?? lastWordEnd
            shots[i].added = length
            if i > 0, let k = words.lastIndex(where: { $0.end <= anchor + Self.sameTime }) {
                shots[i].pause = max(0, anchor - words[k].end)
                shots[i].pauseAfter = k
            }
            inserts.append(Insert(shot: i, anchor: anchor, length: length))
        }
        // 3, 4. Each shot's start in the video.
        for (i, s) in shots.enumerated() where s.broken == nil {
            if let x = take[i], s.silent {
                // Its own time stands after it, at the next word: where the pause is none, at its very start.
                shots[i].start = x + shift(x, before: i)
            } else if let x = take[i] {
                shots[i].start = videoTime(take: x)
            } else if let insert = inserts.first(where: { $0.shot == i }) {
                shots[i].start = insert.anchor + shift(insert.anchor, before: i)
            } else if i == 0 {
                shots[i].start = 0
            } else {
                throw LivenError("`shot.\(s.name)` has no `cue` and no `length`: a shot after the first starts on its words (`cue`) or adds its own time (`length`)")
            }
        }
        // A broken shot stands where the next shot that times starts; those after the last that times, at the end.
        guard let last = shots.indices.last(where: { shots[$0].broken == nil }) else {
            throw LivenError(shots.first?.broken ?? "the movie has no shot that times")
        }
        for i in shots.indices.reversed() where i < last && shots[i].broken != nil { shots[i].start = shots[i + 1].start }
        // 7. The markers the end may name: the beats as numbers, the cued ones in the video's time, and the shots'.
        var beats = (values["beats"] as? [String: Any]) ?? [:]
        for name in cued { if let x = Table.double(beats[name]) { beats[name] = videoTime(take: x) } }
        for s in shots[...last] { beats[s.name] = s.start }
        values["beats"] = beats
        // 5. Each shot's end: the next one's start, and for the last, `end`, its `length` or the words' end.
        for i in 0..<last { shots[i].end = shots[i + 1].start }
        var endFromWords = false
        if let e = values["end"] {
            let known = beats.compactMapValues { Table.double($0) }
            if let d = Table.double(e) {
                shots[last].end = d
            } else if let s = e as? String, !s.hasPrefix("=") {
                shots[last].end = try LivenKit.Scene.seconds(s, beats: known, at: "`end`")
            } else {
                throw LivenError("`end` is \(BingoValues.shown(e)): in a movie with shots it is a number or a marker with an offset, as `end = \"\(shots[last].name)+4\"`, not worked out by a formula")
            }
            if shots[last].end <= shots[last].start {
                throw LivenError("`end` is at \(NarrationWords.time(shots[last].end)), not after `shot.\(shots[last].name)` starts at \(NarrationWords.time(shots[last].start))")
            }
        } else if let l = shots[last].given {
            shots[last].end = shots[last].start + l
            // A last silent shot cued before the last word runs on to the words' end, so none is cut off the video.
            if shots[last].silent, !words.isEmpty { shots[last].end = max(shots[last].end, videoTime(take: lastWordEnd)) }
        } else {
            guard !words.isEmpty else {
                throw LivenError("`shot.\(shots[last].name)` has no words after it and no `length`: give it a `length`, or write `end`")
            }
            shots[last].end = videoTime(take: lastWordEnd)
            endFromWords = true
        }
        // 6. A shot that does not run forward is refused, naming why.
        // A broken shot holds no time, and is not checked; the shot before one is checked against the next that times.
        for i in 0..<last where shots[i].broken == nil && shots[i].end <= shots[i].start {
            guard let next = shots[(i + 1)...].first(where: { $0.broken == nil }) else { continue }
            if next.cued {
                throw LivenError("`shot.\(next.name).cue` lands at \(NarrationWords.time(next.start)), \(next.start == shots[i].start ? "as" : "before") `shot.\(shots[i].name)` starts at \(NarrationWords.time(shots[i].start)): the shots run in the order the file writes them")
            }
            if shots[i].given == nil {
                // It ends where the `length` shot after it adds its time, which is where it starts: it has no words.
                throw LivenError("`shot.\(shots[i].name)` has no `cue` words after it and no `length`: give it a `length`, or a `cue` to the shot after it")
            }
            throw LivenError("`shot.\(next.name)` starts at \(NarrationWords.time(next.start)), not after `shot.\(shots[i].name)` starts at \(NarrationWords.time(shots[i].start)): the shots run in the order the file writes them")
        }
        if shots[last].end <= shots[last].start {
            throw LivenError("`shot.\(shots[last].name)` has no words after it and no `length`: give it a `length`, or write `end`")
        }
        // A board at seconds stands inside its shot; a broken shot holds no time, and its board waits with it.
        for s in shots where s.broken == nil {
            if case .seconds(let x)? = s.board, x > s.length {
                throw LivenError("`shot.\(s.name).board` is \(NarrationWords.time(x)), past the shot's end at \(NarrationWords.time(s.length)): it is seconds in the shot's own time, from 0 to its length")
            }
        }
        for i in shots.indices where i > last {
            shots[i].start = shots[last].end
            shots[i].end = shots[last].end
            beats[shots[i].name] = shots[i].start
        }
        values["beats"] = beats
        end = shots[last].end
        // What each shot says of the words.
        estimated = narration?.estimated ?? false
        heard = narration.map { !$0.estimated } ?? false
        let videoStarts = words.map { videoTime(take: $0.start) }
        for i in shots.indices {
            let inside = videoStarts.indices.filter { videoStarts[$0] >= shots[i].start && videoStarts[$0] < shots[i].end }
            if let a = inside.first, let b = inside.last {
                shots[i].words = a..<(b + 1)
                shots[i].firstWords = words[a..<min(b + 1, a + 8)].map(\.text).joined(separator: " ")
            }
            let anchoredOnWords = shots[i].given != nil && i > 0
            let endOnWords = i < last ? shots[i + 1].cued || (shots[i + 1].given != nil) : i == last && endFromWords
            shots[i].estimated = estimated && (shots[i].cued || anchoredOnWords || endOnWords)
        }
    }

    /// Two times of the take this close are one: a word's end read back as the time a cue on its end gave.
    static let sameTime = 1e-9

    /// The shortest pause in a heard take that `liven check` notes a plain `length` shot standing after: shorter, the
    /// speaker is only drawing breath between words.
    public static let notedPause = 0.25

    /// The start of the word spoken after the one that ends at `x`, a time of the take; nil past the last word.
    static func nextWordStart(after x: Double, in words: [NarrationWords.Word]) -> Double? {
        if let k = words.firstIndex(where: { abs($0.end - x) <= sameTime }) {
            return k + 1 < words.count ? words[k + 1].start : nil
        }
        return words.first(where: { $0.start >= x })?.start
    }

    /// Writes each shot's things into the scene's own `shape` list and `group` table, before anything reads them:
    /// each name scoped as `<shot>/<name>`, each thing with no `in` put in the shot's own group, which stands at the
    /// frame's corner (a split at its half's corner, `half(of:width:height:)`) on a clock started at the shot's marker, so everything in
    /// it runs on the shot's own time. A shot that holds nothing makes no group. The file's own places of what it
    /// lifted are kept in `shapePaths` and `groupPaths`, and `values["shot"]` is taken out: nothing reads it again.
    mutating func lift(_ values: inout [String: Any], width: Double, height: Double) throws {
        var shapes = (values["shape"] as? [Any]) ?? []
        var groups = (values["group"] as? [String: Any]) ?? [:]
        var diagrams = (values["diagram"] as? [Any]) ?? []
        let written = (values["shot"] as? [String: Any]) ?? [:]
        shapePaths = shapes.indices.map { "shape[\($0)]" }
        diagramPaths = diagrams.indices.map { "diagram[\($0)]" }
        groupPaths = [:]
        for shot in shots {
            let table = (written[shot.name] as? [String: Any]) ?? [:]
            let own: [Any] = (table["shape"] as? [Any]) ?? (table["shape"].map { [$0] } ?? [])
            let ownGroups = (table["group"] as? [String: Any]) ?? [:]
            let ownDiagrams: [Any] = (table["diagram"] as? [Any]) ?? (table["diagram"].map { [$0] } ?? [])
            guard !own.isEmpty || !ownGroups.isEmpty || !ownDiagrams.isEmpty else { continue }
            var names = Set(ownGroups.keys)
            for e in own { if let id = (e as? [String: Any])?["id"] as? String { names.insert(id) } }
            for (i, e) in ownDiagrams.enumerated() { names.insert(((e as? [String: Any])?["id"] as? String) ?? "diagram-\(i + 1)") }
            for name in names where name.contains("/") || name.contains(".") {
                throw LivenError("`shot.\(shot.name)` holds `\(name)`: a name in a shot has no `/` or `.`, since the shot's things are known as `\(shot.name)/<name>`")
            }
            func lifted(_ d: [String: Any]) -> [String: Any] {
                var d = d
                CastMembers.scopingNames(&d, ids: names, group: shot.name)
                // A mark, `<name>.<mark>`, names one of the shot's things, by its name in the shot; a move's too.
                func scopedOn(_ v: Any?) -> Any? {
                    guard let v = v as? String, let dot = v.lastIndex(of: "."), names.contains(String(v[..<dot])) else { return v }
                    return CastMembers.scoped(String(v[..<dot]), in: shot.name) + String(v[dot...])
                }
                if d["on"] != nil { d["on"] = scopedOn(d["on"]) }
                if var m = d["move"] as? [String: Any], m["on"] != nil {
                    m["on"] = scopedOn(m["on"]); d["move"] = m
                } else if let list = d["move"] as? [Any] {
                    d["move"] = list.map { e -> Any in
                        guard var m = e as? [String: Any], m["on"] != nil else { return e }
                        m["on"] = scopedOn(m["on"]); return m
                    }
                }
                if let up = d["in"] as? String {
                    if names.contains(up) { d["in"] = CastMembers.scoped(up, in: shot.name) }
                } else {
                    d["in"] = shot.name
                }
                return d
            }
            if groups[shot.name] != nil {
                throw LivenError("`shot.\(shot.name)` makes a group of its name, which the movie already has")
            }
            for name in ownGroups.keys.sorted() {
                guard let g = ownGroups[name] as? [String: Any] else {
                    throw LivenError("`shot.\(shot.name).group.\(name)` is a group, so a table")
                }
                let key = CastMembers.scoped(name, in: shot.name)
                if groups[key] != nil { throw LivenError("`shot.\(shot.name).group.\(name)` is known as `\(key)`, which is already a group's name") }
                groups[key] = lifted(g)
                groupPaths[key] = "shot.\(shot.name).group.\(name)"
            }
            for (i, e) in own.enumerated() {
                guard let d = e as? [String: Any] else {
                    throw LivenError("`shot.\(shot.name).shape[\(i)]` is a shape, so a table")
                }
                shapes.append(lifted(d))
                shapePaths.append("shot.\(shot.name).shape[\(i)]")
            }
            for (i, e) in ownDiagrams.enumerated() {
                guard var d = e as? [String: Any] else {
                    throw LivenError("`shot.\(shot.name).diagram[\(i)]` is a diagram, so a table")
                }
                d["id"] = CastMembers.scoped((d["id"] as? String) ?? "diagram-\(i + 1)", in: shot.name)
                if let up = d["in"] as? String {
                    if names.contains(up) { d["in"] = CastMembers.scoped(up, in: shot.name) }
                } else {
                    d["in"] = shot.name
                }
                diagrams.append(d)
                diagramPaths.append("shot.\(shot.name).diagram[\(i)]")
            }
            let half = Shots.half(of: shot, width: width, height: height)
            let origin = [Double(half?.minX ?? 0), Double(half?.minY ?? 0)]
            groups[shot.name] = ["at": origin, "clock": ["start": shot.start]] as [String: Any]
            groupPaths[shot.name] = "shot.\(shot.name)"
        }
        if !shapes.isEmpty { values["shape"] = shapes }
        if !groups.isEmpty { values["group"] = groups }
        if !diagrams.isEmpty { values["diagram"] = diagrams }
        values["shot"] = nil
        values["scene"] = nil
    }

    /// A scene `shape` entry's table at the place the file writes it, where a shot lifted it there.
    func trued(shape t: Table, at index: Int) -> Table {
        guard index < shapePaths.count, shapePaths[index] != t.path else { return t }
        return Table(t.values, path: shapePaths[index], written: t.written)
    }

    /// A scene `diagram` entry's table at the place the file writes it, where a shot lifted it there.
    func trued(diagram t: Table, at index: Int) -> Table {
        guard index < diagramPaths.count, diagramPaths[index] != t.path else { return t }
        return Table(t.values, path: diagramPaths[index], written: t.written)
    }

    /// Where the file writes the group the scene knows as `name`, where a shot lifted it; nil for any other.
    func path(ofGroup name: String) -> String? { groupPaths[name] }

    /// The shot whose table `path` is under, as `shot.<name>…`; nil for any other path.
    func shotIndex(ofPath path: String) -> Int? {
        guard path.hasPrefix("shot.") else { return nil }
        let rest = path.dropFirst("shot.".count)
        let name = rest.prefix { $0 != "." && $0 != "[" }
        return shots.firstIndex { $0.name == name }
    }

    /// The beats a time written at `path` reads: inside a shot, every marker in the shot's own time and `cut` its
    /// length; elsewhere the scene's as they are.
    func beats(at path: String, scene: [String: Double]) -> [String: Double] {
        guard let k = shotIndex(ofPath: path) else { return scene }
        return beats(ofShot: k, scene: scene)
    }

    /// The beats a time inside shot `k` reads: every marker in the shot's own time, and `cut` its length.
    func beats(ofShot k: Int, scene: [String: Double]) -> [String: Double] {
        let start = shots[k].start
        var out = scene.mapValues { $0 - start }
        out["cut"] = shots[k].length
        return out
    }

    /// Whether a shot Liven draws (a scene, a split, an overlay or a pip) has nothing in it: one still to be drawn.
    static func isEmpty(_ shot: Shot) -> Bool { shot.kind.drawn && !shot.holds }

    /// A split's half of a frame `width` by `height`, its origin at the top left: the left or right half of the
    /// width, or the top or bottom half of the height, on its side. Nil for a shot of another kind. The one place a
    /// split's half is worked out: its things stand at this half's corner and are clipped to it, and the camera's
    /// card takes `cameraHalf`, the other.
    public static func half(of shot: Shot, width: Double, height: Double) -> CGRect? {
        guard shot.kind == .split, let side = shot.side else { return nil }
        switch side {
        case .left: return CGRect(x: 0, y: 0, width: width / 2, height: height)
        case .right: return CGRect(x: width / 2, y: 0, width: width / 2, height: height)
        case .top: return CGRect(x: 0, y: 0, width: width, height: height / 2)
        case .bottom: return CGRect(x: 0, y: height / 2, width: width, height: height / 2)
        }
    }

    /// The half of the frame a split leaves to the camera: the other of `half(of:width:height:)`.
    public static func cameraHalf(of shot: Shot, width: Double, height: Double) -> CGRect? {
        guard let half = half(of: shot, width: width, height: height) else { return nil }
        let frame = CGRect(x: 0, y: 0, width: width, height: height)
        return half.width < frame.width
            ? CGRect(x: half.minX == 0 ? half.width : 0, y: 0, width: half.width, height: height)
            : CGRect(x: 0, y: half.minY == 0 ? half.height : 0, width: width, height: half.height)
    }

    /// A `pip`'s window as a path in the frame's pixels: a rectangle with corners rounded by `windowRounding` of its
    /// height, or a circle. Nil for a shot of another kind.
    public static func windowPath(of shot: Shot, width: Double, height: Double) -> CGPath? {
        guard let box = window(of: shot, width: width, height: height) else { return nil }
        if shot.pip?.window == .disc { return CGPath(ellipseIn: box, transform: nil) }
        let r = box.height * windowRounding
        return CGPath(roundedRect: box, cornerWidth: r, cornerHeight: r, transform: nil)
    }

    /// How round a `pip`'s rectangular window's corners are, as a share of its height.
    public static let windowRounding = 0.08

    /// A `pip`'s window as a box in the frame's pixels, for a frame `width` by `height` with its origin at the top
    /// left: standing in from the two edges of its corner by `windowMargin` of the frame's height, its height
    /// `inset` of the frame's and its width keeping the frame's proportions, or a square of that height for a disc.
    /// Nil for a shot of another kind. Everything that draws, lists or exports the window reads it from here.
    public static func window(of shot: Shot, width: Double, height: Double) -> CGRect? {
        guard shot.kind == .pip, let pip = shot.pip else { return nil }
        let h = pip.inset * height
        let w = pip.window == .disc ? h : h * width / height
        let margin = windowMargin * height
        let left = pip.corner == .bottomLeft || pip.corner == .topLeft
        let top = pip.corner == .topLeft || pip.corner == .topRight
        return CGRect(x: left ? margin : width - margin - w, y: top ? margin : height - margin - h, width: w, height: h)
    }

    /// "6 shots", "1 shot".
    static func count(_ n: Int, _ word: String) -> String { "\(n) \(word)\(n == 1 ? "" : "s")" }

    /// The line `liven check` adds after its first: how many shots of each kind, how many scenes where there are any,
    /// how many shots are silent and how many empty, and the end.
    public var summaryLine: String {
        let kinds = Kind.allCases.compactMap { kind -> String? in
            let n = shots.filter { $0.kind == kind }.count
            return n == 0 ? nil : "\(n) \(kind.rawValue)"
        }
        let empty = shots.filter(Shots.isEmpty).count
        let silent = shots.filter(\.silent).count
        return "shots: \(Shots.count(shots.count, "shot")) (\(kinds.joined(separator: ", ")))"
            + (scenes.isEmpty ? "" : ", \(Shots.count(scenes.count, "scene"))")
            + (silent > 0 ? ", \(silent) silent" : "")
            + (empty > 0 ? ", \(empty) empty" : "") + ", to \(String(format: "%.2f", end)) s"
    }

    /// What `liven shots` prints: a header, then a line a shot with its number, kind, name, start, end and
    /// length, a split's side or a pip's corner and window, whether it adds time (a silent shot the pause it covers and
    /// the time it adds), its first words in quotes (its note
    /// where it has none) and whether it is empty. Each scene's line, flush left, stands before its first shot: its
    /// name, its shots by number, its start and end, and its note in quotes.
    public func listing() -> [String] {
        let header = "shots: \(Shots.count(shots.count, "shot"))"
            + (scenes.isEmpty ? "" : " in \(Shots.count(scenes.count, "scene"))") + ", shoot \(shoot.rawValue), to \(String(format: "%.2f", end)) s"
            + (estimated ? ", estimated from a speaking rate" : "")
        let width = shots.map(\.name.count).max() ?? 0
        func padded(_ s: String, _ n: Int) -> String { s + String(repeating: " ", count: max(0, n - s.count)) }
        let lines = shots.map { s -> String in
            var line = String(format: "%4d", s.number) + "  " + padded(s.kind.rawValue, 8) + " " + padded(s.name, width)
                + " " + NarrationWords.spokenAt(s.start) + " – " + String(format: "%5.2f s", s.end) + "  " + String(format: "%5.2f s", s.length)
            if let side = s.side { line += "  \(side.rawValue) half" }
            if let pip = s.pip { line += "  window \(pip.corner.rawValue)" + (pip.window == .disc ? " disc" : "") }
            if s.silent {
                line += "  (silent: covers " + String(format: "%.2f s", s.pause ?? 0) + ", adds " + String(format: "%.2f s", s.added) + ")"
            } else if s.given != nil {
                line += "  (adds time)"
            }
            if let said = s.firstWords.isEmpty ? s.note : s.firstWords { line += "  \"\(said)\"" }
            if Shots.isEmpty(s) { line += "  empty" }
            return line
        }
        var out = [header]
        for (i, line) in lines.enumerated() {
            if let k = shots[i].scene, scenes[k].shots.lowerBound == i { out.append(sceneLine(scenes[k])) }
            out.append(line)
        }
        return out
    }

    /// A scene's line in `listing()`: "scene opening  shots 1–2  0.00 s – 22.00 s  \"The title and hello\"".
    func sceneLine(_ scene: Scene) -> String {
        let first = shots[scene.shots.lowerBound], last = shots[scene.shots.upperBound - 1]
        let numbers = first.number == last.number ? "shot \(first.number)" : "shots \(first.number)–\(last.number)"
        return "scene \(scene.name)  \(numbers)  " + String(format: "%.2f s", first.start) + " – "
            + String(format: "%.2f s", last.end) + (scene.note.map { "  \"\($0)\"" } ?? "")
    }

    /// Each shot's length in seconds by its name, which `shot_length` reads.
    public var lengths: [String: Double] { Dictionary(uniqueKeysWithValues: shots.map { ($0.name, $0.length) }) }

    /// The shot `name` is the made group of, where it is one.
    func shotIndex(ofGroup name: String) -> Int? { shots.firstIndex { $0.name == name && groupPaths[name] != nil } }

    /// A shot's name is letters, digits, `_` and `-`, so it can be a marker and stand before a `/`; it is not
    /// `cut`, which is a shot's end inside it, nor a `[beats]` name, since it is a marker of its own.
    static func checkName(_ name: String, beats: [String: Any]) throws {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "_-"))
        guard !name.isEmpty, name.unicodeScalars.allSatisfy({ allowed.contains($0) }) else {
            throw LivenError("`shot.\(name)` is not a shot's name: a name is letters, digits, `_` and `-`")
        }
        if name == "cut" {
            throw LivenError("`shot.cut` is not a shot's name: inside a shot, `cut` is the shot's end")
        }
        if name == "script" {
            throw LivenError("`shot.script` is not a shot's name: `#script` in a prompt names the movie's script")
        }
        if beats[name] != nil {
            throw LivenError("`shot.\(name)` and `beats.\(name)` are both markers of one name: a shot's start is a marker of its name, so rename one")
        }
    }

    /// Refuses what a shot's things may not say, and says whether it holds any: its `shape` a list of tables and
    /// its `group` a table of groups, none of them standing `on` an anchor, since each is in the shot's group.
    static func checkThings(_ s: Table) throws -> Bool {
        var holds = false
        // The one `on` a shot's thing may say names one of the shot's own things and a part of it, a set's mark,
        // which `Scene.init` refuses where that thing is no set's sprite.
        var names = Set<String>()
        for shape in (try? s.tables("shape")) ?? [] { if let id = shape.values["id"] as? String { names.insert(id) } }
        if let groups = try? s.table("group") { names.formUnion(groups.values.keys) }
        func mark(_ v: Any?) -> Bool {
            guard let v = v as? String, let dot = v.lastIndex(of: ".") else { return false }
            return names.contains(String(v[..<dot]))
        }
        for shape in try s.tables("shape") {
            holds = true
            if shape.has("on"), !mark(shape.values["on"]) {
                throw LivenError("\(shape.here("on")) stands a thing on an anchor, but a shot's things are in the shot: place it with `at` in the shot's own space")
            }
        }
        for diagram in try s.tables("diagram") {
            holds = true
            if diagram.has("on") {
                throw LivenError("\(diagram.here("on")) stands a thing on an anchor, but a shot's things are in the shot: place it with `at` in the shot's own space")
            }
        }
        if let groups = try s.table("group") {
            for name in groups.values.keys.sorted() {
                holds = true
                guard let g = try? groups.table(name) else { throw LivenError("\(groups.here(name)) is a group, so a table") }
                if g.has("on"), !mark(g.values["on"]) {
                    throw LivenError("\(g.here("on")) stands a group on an anchor, but a shot's things are in the shot: place it with `at` in the shot's own space")
                }
            }
        }
        return holds
    }

    /// A word of `table` that must be one of `T`'s, nil where it is not written.
    static func choice<T: RawRepresentable & CaseIterableName>(_ table: Table, _ key: String, _ type: T.Type) throws -> T? where T.RawValue == String {
        guard let word = try table.string(key) else { return nil }
        guard let v = T(rawValue: word) else {
            throw LivenError("\(table.here(key)) is \"\(word)\": it is \(T.names.map { "\"\($0)\"" }.joined(separator: " or "))")
        }
        return v
    }

    /// The window keys `table` writes over `base` key by key: `corner`, `inset` from 0.1 to 0.5 and `window`.
    static func readPiP(_ table: Table, over base: PiP) throws -> PiP {
        var out = base
        if let c = try choice(table, "corner", Corner.self) { out.corner = c }
        if table.has("inset") {
            guard let i = try table.number("inset"), (0.1...0.5).contains(i) else {
                throw LivenError("\(table.here("inset")) is the window's height as a share of the frame's, a number from 0.1 to 0.5")
            }
            out.inset = i
        }
        if let w = try choice(table, "window", Window.self) { out.window = w }
        return out
    }

    /// A shot's `board`, nil where it writes none: a marker's name, or seconds in the shot's own time from 0, which
    /// `time` holds to the shot's length once it is known. A camera or footage shot's board is its card, so it has none.
    static func readBoard(_ s: Table, kind: Kind) throws -> Board? {
        guard let v = s.values["board"] else { return nil }
        if !kind.drawn {
            throw LivenError("\(s.here("board")) is in a \(kind.rawValue) shot, whose board is its card: leave it out")
        }
        if let name = v as? String {
            let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "_-"))
            guard !name.isEmpty, name.unicodeScalars.allSatisfy({ allowed.contains($0) }) else {
                throw LivenError("\(s.here("board")) is \"\(name)\", which is not a marker's name: write a marker's name, as `board = \"hundred\"`, or seconds in the shot's own time, as `board = 1.5`")
            }
            return .marker(name)
        }
        guard let x = Table.double(v) else {
            throw LivenError("\(s.here("board")) is \(BingoValues.shown(v)): it is a marker's name, as `board = \"hundred\"`, or seconds in the shot's own time, as `board = 1.5`")
        }
        guard x >= 0, x.isFinite else {
            throw LivenError("\(s.here("board")) is \(BingoValues.shown(v)): it is seconds in the shot's own time, from 0 to its length")
        }
        return .seconds(x)
    }

    /// The `scrim` of `table` merged over `base` key by key, or `base` where it writes none.
    static func readScrim(_ table: Table, over base: Scrim) throws -> Scrim {
        guard let s = try table.table("scrim") else { return base }
        try s.only(["color", "opacity"])
        var out = base
        if let c = try s.string("color") { out.color = c }
        if s.has("opacity") {
            guard let o = try s.number("opacity"), (0...1).contains(o) else {
                throw LivenError("\(s.here("opacity")) is a number from 0 to 1")
            }
            out.opacity = o
        }
        return out
    }

    /// The shots' names in the order the file writes them, from its text; sorted where the text cannot say.
    static func shotOrder(_ shots: [String: Any], text: String, at url: URL) -> [String] {
        let written: [String]?
        if url.pathExtension == "json" {
            written = JSONOrder.objectKeys(in: text, path: ["shot"])
        } else {
            written = (try? SceneFile(text: text))?.keys(at: SceneFile.Address([.key("shot")]))
        }
        guard let written, Set(written) == Set(shots.keys) else { return shots.keys.sorted() }
        return written
    }

    /// Each scrim's color made the hex the style gives it: the style's ground where none was written, else a
    /// role of the style or hex, refused where it is neither.
    mutating func resolveScrims(_ style: Style) throws {
        func resolve(_ scrim: inout Scrim, at path: String) throws {
            if scrim.color == Shots.groundColor { scrim.color = style.ground.color; return }
            guard scrim.color.hasPrefix("#") || style.has(scrim.color) else {
                throw LivenError("`\(path).scrim.color` is \"\(scrim.color)\", which is neither hex nor a color of style `\(style.name)`")
            }
            scrim.color = try style.hex(scrim.color)
        }
        let written = scrim.color
        try resolve(&scrim, at: "shots")
        for i in shots.indices {
            guard var s = shots[i].scrim else { continue }
            // A shot that wrote no color of its own has the video's, already resolved.
            if s.color == written { s.color = scrim.color } else { try resolve(&s, at: "shot.\(shots[i].name)") }
            shots[i].scrim = s
        }
    }
}

/// An enum whose words a refusal can list.
protocol CaseIterableName {
    static var names: [String] { get }
}

extension Shots.Shoot: CaseIterableName { static var names: [String] { ["camera", "voice-over"] } }
extension Shots.Side: CaseIterableName { static var names: [String] { ["right", "left", "top", "bottom"] } }
extension Shots.Kind: CaseIterableName { static var names: [String] { allCases.map(\.rawValue) } }
extension Shots.Corner: CaseIterableName { static var names: [String] { ["bottom-right", "bottom-left", "top-right", "top-left"] } }
extension Shots.Window: CaseIterableName { static var names: [String] { ["rect", "disc"] } }

extension Shots.Kind {
    /// Whether Liven draws the shot's things: false for `camera` and `footage`, which hold none.
    public var drawn: Bool { self != .camera && self != .footage }
    /// The kind with its article, as a refusal says it: "a graphic", "an overlay".
    var named: String { (self == .overlay ? "an " : "a ") + rawValue }
}

extension SceneFile.Address: @unchecked Sendable {}
