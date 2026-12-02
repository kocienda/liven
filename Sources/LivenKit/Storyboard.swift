import Foundation

/// A breakdown seen as boards: one a shot, in the shots' order, each with what a storyboard shows of its shot. Its
/// head (number, kind, name, note), its stretch of the video, the words spoken across it, the markers inside it, its
/// length against the longest shot's, and the frame its picture is drawn at, the board frame, with whether a `board`
/// key pins it. It is read from what the scene already knows, the breakdown, the narration and the schedule, and
/// changes nothing in the drawing. `liven storyboard`, File ▸ Export Storyboard… and the app's Storyboard all read it.
public struct Storyboard: Equatable, Sendable {
    /// Where a board's frame comes from.
    public enum Pin: Equatable, Sendable {
        /// The default, worked out from when the shot's things land and leave: a hollow pin.
        case worked
        /// The shot's `board` key: a solid pin.
        case pinned
        /// The shot's `board` names a marker that is not inside the shot: the default is drawn, the pin hollow, and
        /// `liven check` notes it.
        case missing(String)
    }

    /// A marker inside a shot: its name and its time in the shot's own time.
    public struct Marker: Equatable, Sendable {
        public var name: String
        public var time: Double
    }

    /// A word spoken across a shot, with when it starts in the video's time.
    public struct Spoken: Equatable, Sendable {
        public var text: String
        public var start: Double
    }

    public struct Board: Equatable, Sendable {
        /// The shot's place among all the shots, from 1.
        public var number: Int
        public var name: String
        public var kind: Breakdown.Kind
        public var note: String?
        /// Where the shot starts and ends, in the video's seconds.
        public var start: Double
        public var end: Double
        public var length: Double { end - start }
        /// Its length as a share of the longest shot's, from 0 to 1, so bars compare down the grid.
        public var share: Double
        /// The words spoken across it, in order.
        public var words: [Spoken]
        /// The words joined with spaces; empty for none.
        public var caption: String { words.map(\.text).joined(separator: " ") }
        /// The markers inside it, earliest first, each in the shot's own time; a shot's own start marker is not one.
        public var markers: [Marker]
        /// The frame of the drawing its picture is, nil for a broken shot or one too short for a frame of its own.
        public var frame: Int?
        /// That frame's time in the video, and in the shot's own time, where the pin stands on its bar.
        public var time: Double?
        public var ownTime: Double? { time.map { $0 - start } }
        public var pin: Pin
        /// Why its cue lands on no word, for a shot read leniently: its board shows this in the picture's place.
        public var broken: String?
        /// Where the file writes the shot: `shot.<name>`.
        public var address: SceneFile.Address
    }

    /// A run of boards under one head: a scene's shots, or the shots before the first scene, which have no head.
    public struct Section: Equatable, Sendable {
        /// The scene's name and note; nil for the shots before the first scene, and for every shot where there are no scenes.
        public var name: String?
        public var note: String?
        /// Its boards, by their places in `boards`.
        public var boards: Range<Int>
        public init(name: String?, note: String?, boards: Range<Int>) {
            self.name = name
            self.note = note
            self.boards = boards
        }
    }

    public var boards: [Board]
    /// The boards in their scenes, in order, together every board once: one section with no name where the
    /// breakdown has no scenes.
    public var sections: [Section] = []
    /// The longest shot's length, which every bar is drawn against.
    public var longest: Double
    /// What `liven check` notes: each `board` that names a marker not inside its shot. A note, never a refusal.
    public var notes: [String]

    /// The storyboard of a breakdown, from the scene's narration, its schedule and the frames each shot holds.
    static func make(_ breakdown: Breakdown, narration: NarrationWords?, schedule: SceneSchedule, frames: [Range<Int>], fps: Double) -> Storyboard {
        let shotNames = Set(breakdown.shots.map(\.name))
        let longest = breakdown.shots.filter { $0.broken == nil }.map(\.length).max() ?? 0
        var notes: [String] = []
        let boards = breakdown.shots.enumerated().map { k, shot -> Board in
            let words: [Spoken] = shot.words.map { range in
                (narration?.words[range] ?? []).map { Spoken(text: $0.text, start: breakdown.videoTime(take: $0.start)) }
            } ?? []
            let markers = schedule.beats
                .filter { !shotNames.contains($0.name) && $0.time >= shot.start && $0.time < shot.end }
                .map { Marker(name: $0.name, time: $0.time - shot.start) }
            var board = Board(number: shot.number, name: shot.name, kind: shot.kind, note: shot.note, start: shot.start, end: shot.end,
                              share: longest > 0 ? min(1, shot.length / longest) : 0, words: words, markers: markers, frame: nil, time: nil,
                              pin: .worked, broken: shot.broken, address: shot.address)
            guard shot.broken == nil, k < frames.count, !frames[k].isEmpty else { return board }
            let range = frames[k]
            /// The first frame at or after `t`, held to the shot's frames.
            func frame(atOrAfter t: Double) -> Int { min(max(Int((t * fps - 1e-9).rounded(.up)), range.lowerBound), range.upperBound - 1) }
            var pinned: Double?
            switch shot.board {
            case .seconds(let x)?: pinned = shot.start + x
            case .marker(let name)?:
                let at = name == "cut" ? shot.end : schedule.beats.first { $0.name == name }?.time
                if let at, at >= shot.start, at <= shot.end {
                    pinned = at
                } else {
                    board.pin = .missing(name)
                    notes.append("`shot.\(shot.name).board` names `\(name)`, which is not a marker inside the shot: its board shows the frame Liven chooses")
                }
            case nil: break
            }
            let f: Int
            if let pinned {
                f = frame(atOrAfter: pinned)
                board.pin = .pinned
            } else {
                f = defaultFrame(shot, range: range, schedule: schedule, fps: fps)
            }
            board.frame = f
            board.time = Double(f) / fps
            return board
        }
        return Storyboard(boards: boards, sections: sections(of: breakdown), longest: longest, notes: notes)
    }

    /// A breakdown's shots as sections: those before the first scene under no head, then each scene's run.
    static func sections(of breakdown: Breakdown) -> [Section] {
        let count = breakdown.shots.count
        let opens = breakdown.scenes.first?.shots.lowerBound ?? count
        let before = opens > 0 ? [Section(name: nil, note: nil, boards: 0..<opens)] : []
        return before + breakdown.scenes.map { Section(name: $0.name, note: $0.note, boards: $0.shots) }
    }

    /// The fullest frame of a shot, not its last: the moment the last of its things has landed, provided nothing has
    /// started to leave; else the frame just before the first thing leaves; else its last frame. A camera or footage shot's
    /// board is its card, which every frame of it shows alike: its first.
    static func defaultFrame(_ shot: Breakdown.Shot, range: Range<Int>, schedule: SceneSchedule, fps: Double) -> Int {
        let last = range.upperBound - 1
        if !shot.kind.drawn { return range.lowerBound }
        let inside = schedule.items.filter { item in
            let steps = item.address.steps
            return !item.hidden && steps.count > 2 && steps.starts(with: shot.address.steps)
        }
        var landed: Double?
        var leaves: Double?
        for item in inside {
            // When it has arrived and finished making itself: its flight or appearance, its typing and its drawing.
            let done = item.acts.filter { ["fly", "appear", "type", "draw"].contains($0.name) }.map(\.end).reduce(item.arrives, max)
            if done < shot.end { landed = max(landed ?? -.infinity, done) }
            // When it starts to leave: its exit or tuck starts, or it is gone by another act.
            let going = item.acts.filter { ["exit", "tuck"].contains($0.name) }.map(\.start).reduce(item.leaves, min)
            if going < shot.end { leaves = min(leaves ?? .infinity, going) }
        }
        if let landed, leaves.map({ landed < $0 }) ?? true {
            return min(max(Int((landed * fps - 1e-9).rounded(.up)), range.lowerBound), last)
        }
        if let leaves {
            return min(max(Int((leaves * fps - 1e-9).rounded(.up)) - 1, range.lowerBound), last)
        }
        return last
    }
}

extension Scene {
    /// The scene's storyboard, where it is written as a breakdown; nil for any other scene.
    public var storyboard: Storyboard? {
        guard let breakdown = env.breakdown, let frames = shotFrames else { return nil }
        return Storyboard.make(breakdown, narration: env.narration, schedule: schedule, frames: frames, fps: env.fps)
    }
}
