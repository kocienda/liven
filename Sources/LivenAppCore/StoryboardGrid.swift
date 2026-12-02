// The Storyboard's grid and its boards without a window. `StoryboardGrid` is how the grid is laid out: the board size
// its slider sets, kept in the defaults for every window, how many boards of that size fit a row and how wide each is
// drawn so the row ends flush at the pane's right margin, and how tall a board stands, its picture in the scene's own
// proportions. `StoryboardListing` is what each board says: its head words with the stage it has reached, its note and
// its words, its length bar's geometry and whether it has anything to play, all read from the engine's `Storyboard` so
// nothing is worked out twice. `StoryboardPlay` is how long a board that has played holds its last frame before it
// shows its board frame again. `StoryboardScrubber` is a board's bar as a control over its own shot: the track from
// the shot's start to its cut, the knob at the frame the board shows, the frame a point on the track seeks to and the
// readout of where the knob stands against the shot's length.

import Foundation
import LivenKit

public enum StoryboardGrid {
    /// The widths a board may be asked for, in points: the slider's two ends.
    public static let range: ClosedRange<Double> = 140...420
    /// The width a board is asked for where none was chosen.
    public static let standard: Double = 220
    /// The board's bands above and below its picture, in points: the head, the bar's row, `StoryboardScrubber.row`,
    /// and the caption's lines.
    public static let head: Double = 22, bar: Double = StoryboardScrubber.row, captionLine: Double = 15, captionLines = 3
    /// The room between the picture and the bands, in points.
    public static let inset: Double = 4

    /// The pin on a board's length bar, in points: its dot's width, and the selection ring drawn round it when it is
    /// chosen, standing `ringGap` outside the dot with a line `ringWidth` wide.
    public static let pinDot: Double = 10, ringGap: Double = 2.5, ringWidth: Double = 2
    /// How far the length bar stands in from each side of its board: the outer radius of the pin's ring, so a pin and
    /// its ring are whole at the bar's start and at its end. The head and the caption keep their own margin.
    public static var barInset: Double { pinDot / 2 + ringGap + ringWidth / 2 }

    /// The buttons at the bar's left, Back to Start and then Play, in points: each one's width and height, and the
    /// room between them and the bar's lead, which the pin's ring then stands in from.
    public static let play: Double = 16, playGap: Double = 4
    /// Where the bar starts from the board's left side: past the two buttons and in by the pin's ring.
    public static var barLead: Double { 2 * play + playGap + barInset }

    /// The width the bar is laid along on a board `board` points wide.
    public static func barWidth(board: Double) -> Double { max(0, board - barLead - barInset) }

    /// A point's place along the bar, from the bar's start, for a point `x` points from the board's left side; and
    /// back again.
    public static func barPlace(ofPoint x: Double) -> Double { x - barLead }
    public static func point(ofBarPlace x: Double) -> Double { x + barLead }

    /// `size` held to the slider's range.
    public static func held(_ size: Double) -> Double {
        size.isFinite ? min(max(size, range.lowerBound), range.upperBound) : standard
    }

    /// The board size the pane was last left at, one value for every window; the standard where none was chosen.
    public static var board: Double {
        get { board(in: .standard) }
        set { setBoard(newValue, in: .standard) }
    }

    static let key = "StoryboardBoard"

    public static func board(in defaults: UserDefaults) -> Double {
        defaults.object(forKey: key) == nil ? standard : held(defaults.double(forKey: key))
    }

    public static func setBoard(_ size: Double, in defaults: UserDefaults) {
        defaults.set(held(size), forKey: key)
    }

    /// The row a pane `width` wide holds at a board size, by the Cast's rule (`CastGrid.row`) on the Storyboard's
    /// range: as many boards as fit between the margins a gap apart, at least one, stretched to end at the margin.
    public static func row(width: Double, board: Double, margin: Double, gap: Double) -> CastGrid.Row {
        let room = max(0, width - 2 * margin)
        let size = held(board)
        let columns = max(1, Int(((room + gap) / (size + gap)).rounded(.down)))
        let cell = ((room - gap * Double(columns - 1)) / Double(columns)).rounded(.down)
        return CastGrid.Row(columns: columns, cell: max(cell, 1))
    }

    /// The picture's height in a board `cell` wide, in the frame's proportions, to the whole point.
    public static func pictureHeight(cell: Double, frameWidth: Double, frameHeight: Double) -> Double {
        guard frameWidth > 0, frameHeight > 0 else { return (cell * 9 / 16).rounded() }
        return (cell * frameHeight / frameWidth).rounded()
    }

    /// A whole board's height: the head, the picture, the bar and the caption, with the room between them.
    public static func boardHeight(cell: Double, frameWidth: Double, frameHeight: Double) -> Double {
        head + pictureHeight(cell: cell, frameWidth: frameWidth, frameHeight: frameHeight) + inset + bar + StoryboardScrubber.times + inset
            + captionLine * Double(captionLines)
    }

    /// The pixel size a picture shown `points` wide is drawn at on a screen of `scale` pixels a point, in the frame's
    /// proportions, and the engine's scale that draws a frame at it.
    public static func pixels(points: Double, scale: Double, frameWidth: Double, frameHeight: Double) -> (width: Int, height: Int, scale: Double) {
        let width = max(8, Int((points * max(scale, 1)).rounded()))
        let height = max(8, Int((Double(width) * frameHeight / max(frameWidth, 1)).rounded()))
        return (width, height, Double(width) / max(frameWidth, 1))
    }
}

public enum StoryboardListing {
    /// One board as the grid draws it.
    public struct Board: Equatable {
        /// The shot's name, the board's identity.
        public var name: String
        /// The head's words: number, kind and name, as the sheet writes them.
        public var head: String
        /// The stage the shot has reached, as the Breakdown tab says it.
        public var stage: BreakdownList.Stage
        /// The shot's note, empty where it has none.
        public var note: String
        /// The words spoken across it, quoted; empty for none.
        public var words: String
        /// Its length as the bar's end writes it.
        public var length: String
        /// Why its cue lands on no word: its picture's place shows this. Nil for a board that draws.
        public var broken: String?
        /// The frame its picture is drawn at, and that frame's time in the video; nil where nothing is drawn.
        public var frame: Int?
        public var time: Double?
        /// Whether its pin is the shot's own `board` key.
        public var pinned: Bool
        /// Whether it has anything to play: a drawn shot that holds things, whose cue lands and which holds a frame.
        /// A camera or footage shot's card, an empty shot and a broken one have none, and their play button is off.
        public var playable: Bool
        /// The model's board, for the bar's geometry at any width.
        public var model: Storyboard.Board

        /// The bar laid along `width` points: the track less the length's label, and the whole of it the shot's own
        /// time, start to cut, with a tick a marker and the pin. The sheet draws a shot's length against the longest
        /// shot's; a board's bar is a control over its own shot alone, so its length is its track.
        public func bar(width: Double) -> StoryboardSheet.Bar {
            var own = model
            own.share = 1
            return StoryboardSheet.bar(own, width: width)
        }
    }

    /// The grid's sections: each scene's boards under its head, and the boards before the first scene under none; one
    /// section of every board where the breakdown has no scenes.
    public static func sections(of storyboard: Storyboard) -> [Storyboard.Section] {
        storyboard.sections.isEmpty ? [Storyboard.Section(name: nil, note: nil, boards: storyboard.boards.indices)] : storyboard.sections
    }

    /// A board's place in the grid, its section and its place in the section, from its place among all the boards.
    public static func place(of board: Int, in sections: [Storyboard.Section]) -> (section: Int, item: Int)? {
        guard let s = sections.firstIndex(where: { $0.boards.contains(board) }) else { return nil }
        return (s, board - sections[s].boards.lowerBound)
    }

    /// A board's place among all the boards from its place in the grid; an item past a section's last, as a drop's gap
    /// at a section's end is, counts on from its section's first board.
    public static func board(section: Int, item: Int, in sections: [Storyboard.Section]) -> Int? {
        guard sections.indices.contains(section) else { return nil }
        return sections[section].boards.lowerBound + item
    }

    /// The boards of a storyboard, in the shots' order, each with its stage from the breakdown's shot.
    public static func boards(of storyboard: Storyboard, breakdown: Breakdown) -> [Board] {
        let shots = Dictionary(breakdown.shots.map { ($0.name, $0) }, uniquingKeysWith: { a, _ in a })
        return storyboard.boards.map { board in
            let stage = shots[board.name].map { BreakdownList.stage(of: $0, heard: breakdown.heard) } ?? .proposed
            let pinned: Bool
            if case .pinned = board.pin { pinned = true } else { pinned = false }
            let playable = board.kind.drawn && board.broken == nil && board.frame != nil && shots[board.name]?.holds == true
            return Board(name: board.name, head: StoryboardSheet.headLine(board), stage: stage, note: board.note ?? "",
                         words: board.caption.isEmpty ? "" : "\u{201C}\(board.caption)\u{201D}", length: StoryboardSheet.length(board),
                         broken: board.broken, frame: board.frame, time: board.time, pinned: pinned, playable: playable, model: board)
        }
    }
}

/// A board played in place: the window's own Play run inside its shot, the board showing the frames as they come.
/// When the play ends, or is paused, the board holds the frame it stopped on for `hold` seconds, each touch of the
/// board starting the wait again, and then shows its board frame once more.
public enum StoryboardPlay {
    public static let hold: Double = 1.5
}

/// A board's bar as the shot's own timeline. The track runs from the shot's start to its cut whatever the other shots'
/// lengths; the one knob stands at the frame the board shows, its board frame at rest, the playhead while the shot
/// plays or holds what it played and the pointer while the track is dragged; a press or a drag on the track seeks the
/// window's playhead to the frame under it; and the readout at the bar's right says the knob's time in the shot against
/// the shot's length.
public enum StoryboardScrubber {
    /// The bar's row and its track's thickness, in points: the row tall enough to grab, the track thick enough to read.
    public static let row: Double = 26, track: Double = 6
    /// The knob's width, the one big handle on the track.
    public static let knob: Double = 14
    /// Where the track's middle stands down the bar's row, from its top: low in the row, the knob whole beneath it,
    /// so the flag above the track stands clear of the knob; and the track's top, above which a press takes up the
    /// flag.
    public static var trackMid: Double { row - knob / 2 - 1 }
    public static var trackTop: Double { trackMid - track / 2 }
    /// The times' row under the bar's row, in points: the knob's time under the track's start, the shot's length
    /// under its end, and Set as Board Frame's button between them. Nothing shares the bar's row with the track, so
    /// the track runs the board's whole width.
    public static let times: Double = 14
    /// Set as Board Frame's button, in the middle of the times' row: its width and height.
    public static let button: Double = 14
    /// A marker's notch, short under the track: how far below the track's bottom edge it starts, its length and its
    /// width; and how far either side of it the pointer names its marker.
    public static let notchGap: Double = 1, notch: Double = 3, notchWidth: Double = 1.5, notchReach: Double = 4
    /// The notch's top down the bar's row, from its top.
    public static var notchTop: Double { trackMid + track / 2 + notchGap }

    /// The marker whose notch stands nearest `x` points along a track `length` points long, within `notchReach`; nil
    /// where none does. A camera or footage shot's board names its markers too.
    public static func marker(atX x: Double, of board: Storyboard.Board, length: Double) -> Storyboard.Marker? {
        board.markers
            .map { (marker: $0, gap: abs(place(ofOwn: $0.time, of: board, length: length) - x)) }
            .filter { $0.gap <= notchReach }
            .min { $0.gap < $1.gap }?.marker
    }

    /// The frame a board shows, which its knob stands at: its board frame at rest; the playhead's time in the video
    /// while its shot plays or holds the frame it stopped on; the shot's own time under the pointer while its track is
    /// pressed or dragged.
    public enum Shown: Equatable {
        case rest
        case played(Double)
        case seeking(Double)
    }

    /// The shot's own time a board shows, held to the shot: nil at rest for a board with no board frame, a broken
    /// shot's.
    public static func ownTime(_ shown: Shown, of board: Storyboard.Board) -> Double? {
        let own: Double?
        switch shown {
        case .rest: own = board.broken == nil ? board.ownTime : nil
        case .played(let time): own = time - board.start
        case .seeking(let time): own = time
        }
        return own.map { min(max($0, 0), max(board.length, 0)) }
    }

    /// The place along a track `length` points long of the shot's own time `own`.
    public static func place(ofOwn own: Double, of board: Storyboard.Board, length: Double) -> Double {
        guard board.length > 0 else { return 0 }
        return length * min(max(own / board.length, 0), 1)
    }

    /// Where the knob stands along a track `length` points long: nil for a camera or footage shot's board, whose card
    /// has no frame to show, and for a broken shot's.
    public static func knob(_ shown: Shown, of board: Storyboard.Board, length: Double) -> Double? {
        guard board.kind.drawn, board.broken == nil, let own = ownTime(shown, of: board) else { return nil }
        return place(ofOwn: own, of: board, length: length)
    }

    /// The shot's own time at `x` points along a track `length` points long, held to the shot.
    public static func ownTime(atX x: Double, of board: Storyboard.Board, length: Double) -> Double {
        guard length > 0, board.length > 0 else { return 0 }
        return min(max(x / length, 0), 1) * board.length
    }

    /// The frame of the video a press or a drag at `x` points along the track seeks to: the frame showing at the
    /// shot's own time there, held to `frames`, the frames the shot holds; nil for a shot that holds none.
    public static func frame(atX x: Double, of board: Storyboard.Board, length: Double, fps: Double, frames: Range<Int>) -> Int? {
        guard !frames.isEmpty, fps > 0 else { return nil }
        let time = board.start + ownTime(atX: x, of: board, length: length)
        let f = Int((time * fps + 1e-6).rounded(.down))
        return min(max(f, frames.lowerBound), frames.upperBound - 1)
    }

    /// The readout: the knob's time in the shot against the shot's length, as `0:12.4 / 1:26.2`, or the knob's time
    /// alone where the board is compact; a board with no knob time reads from the shot's start.
    public static func readout(own: Double?, of board: Storyboard.Board, compact: Bool = false) -> String {
        let length = max(board.length, 0)
        let at = clock(min(max(own ?? 0, 0), length))
        return compact ? at : "\(at) / \(clock(length))"
    }

    /// Seconds as minutes, seconds and tenths, `1:26.2`, the tenths cut down so the readout never runs ahead of the
    /// frame it names.
    public static func clock(_ seconds: Double) -> String {
        let tenths = Int((max(seconds, 0) * 10 + 1e-6).rounded(.down))
        let minutes = tenths / 600, rest = tenths % 600
        let whole = rest / 10
        return "\(minutes):\(whole < 10 ? "0" : "")\(whole).\(rest % 10)"
    }

    /// The track's length on a board `board` points wide: all of the bar after the play button.
    public static func trackLength(board: Double) -> Double { StoryboardGrid.barWidth(board: board) }
}

extension StoryboardListing.Board {
    /// The bar laid along a track `length` points long: its ticks and its pin at their share of the shot's own time,
    /// which `StoryboardPin` reads a point on the track against.
    public func track(length: Double) -> StoryboardSheet.Bar {
        bar(width: length + StoryboardSheet.lengthLabel)
    }
}

/// The board frame on a board's bar: a small flag standing above the track where the knob comes home, solid where the
/// shot's `board` key pins it and hollow where Liven chose it. A press on the flag takes it up and a drag moves it,
/// written through `StoryboardPin` with the marker snap; a press on the track below it seeks. Set as Board Frame,
/// offered while the knob stands anywhere but the flag, pins the frame the board shows.
public enum StoryboardFlag {
    /// How far either side of the flag's pole a press takes it up, in points.
    public static let reach: Double = 6
    /// The pennant's width and height, in points.
    public static let width: Double = 7, height: Double = 6

    /// Where the flag stands along a track `length` points long: the board frame's place, nil for a camera or
    /// footage shot's board and a broken one's, which have no frame to pin.
    public static func place(of board: Storyboard.Board, length: Double) -> Double? {
        StoryboardScrubber.knob(.rest, of: board, length: length)
    }

    /// Whether a point `x` points along the track and `y` points from the bar's row's top takes up the flag at
    /// `flag`: above the track, whose top is `trackTop` points from the row's top, and within `reach` of the pole.
    public static func hits(x: Double, y: Double, flag: Double?, trackTop: Double) -> Bool {
        guard let flag else { return false }
        return y < trackTop && abs(x - flag) <= reach
    }

    /// Whether Set as Board Frame is offered: the knob stands at a frame other than the board frame, by half a frame
    /// or more at `fps`, on a board that has a frame to pin.
    public static func offersSet(_ shown: StoryboardScrubber.Shown, of board: Storyboard.Board, fps: Double) -> Bool {
        guard board.kind.drawn, board.broken == nil, fps > 0, let home = board.ownTime,
              let own = StoryboardScrubber.ownTime(shown, of: board) else { return false }
        return abs(own - home) >= 0.5 / fps
    }

    /// What Set as Board Frame writes for the knob at the shot's own time `own` on the `k`th board: the frame shown
    /// there, pinned as Set Board Frame at Playhead pins it, a marker's name where a marker falls within half a frame.
    public static func pin(own: Double, shot k: Int, in storyboard: Storyboard, fps: Double) -> Result<(shot: String, board: Breakdown.Board), Placing.Refusal> {
        guard storyboard.boards.indices.contains(k) else { return StoryboardPin.board(atFrame: 0, fps: fps, shot: nil, in: storyboard) }
        let frame = Int(((storyboard.boards[k].start + own) * fps).rounded())
        return StoryboardPin.board(atFrame: frame, fps: fps, shot: k, in: storyboard)
    }
}

/// The board frame retargeted from a board or the Score: what a point on a board's length bar writes into the shot's
/// `board` key, a marker's name where the point is within `snap` of the marker's tick, so the board follows the marker
/// when the take is retimed, else seconds in the shot's own time; what Set Board Frame at Playhead writes for the
/// frame the playhead is on; and the frame a pointer across a board's picture scrubs to. Seconds are written to two
/// places, cut down rather than rounded, so the frame the engine shows for them is the frame pointed at and never the
/// one after it.
public enum StoryboardPin {
    /// How near a marker's tick, in points, a point on the bar snaps to the marker.
    public static let snap: Double = 6

    /// Seconds cut down to two places, held to the shot's length cut down too, with no hair to lift it, since the
    /// engine refuses a `board` past the length as it reads it.
    static func written(_ seconds: Double, length: Double) -> Double {
        let cut = (seconds * 100 + 1e-6).rounded(.down) / 100, most = (length * 100).rounded(.down) / 100
        return min(max(0, cut), max(0, most))
    }

    /// The shot's own time at `x` points along its bar: the filled length is the shot from its start to its cut.
    public static func ownTime(atX x: Double, of board: Storyboard.Board, bar: StoryboardSheet.Bar) -> Double {
        guard bar.length > 0, board.length > 0 else { return 0 }
        return min(max(x / bar.length, 0), 1) * board.length
    }

    /// What a press or a drag at `x` points along the bar writes: the marker whose tick is nearest, within `snap`, or
    /// the seconds there.
    public static func board(atX x: Double, of board: Storyboard.Board, bar: StoryboardSheet.Bar) -> Breakdown.Board {
        let near = zip(board.markers, bar.ticks).map { (marker: $0.0, gap: abs($0.1 - x)) }.filter { $0.gap <= snap }
        if let marker = near.min(by: { $0.gap < $1.gap })?.marker { return .marker(marker.name) }
        return .seconds(written(ownTime(atX: x, of: board, bar: bar), length: board.length))
    }

    /// Where on the bar a pin written as `pin` stands, in points; nil for a marker the shot does not hold.
    public static func x(of pin: Breakdown.Board, on board: Storyboard.Board, bar: StoryboardSheet.Bar) -> Double? {
        let own: Double
        switch pin {
        case .seconds(let x): own = x
        case .marker(let name):
            guard let marker = board.markers.first(where: { $0.name == name }) else { return nil }
            own = marker.time
        }
        guard board.length > 0 else { return 0 }
        return bar.length * min(max(own / board.length, 0), 1)
    }

    /// Set Board Frame at Playhead: the shot the playhead's frame `frame` is in, the `k`th board, pinned at that
    /// frame, a marker's name where a marker of the shot falls within half a frame of it. Refused outside a shot, for
    /// a camera or footage shot, whose board is its card, and for a shot whose cue lands on no word.
    public static func board(atFrame frame: Int, fps: Double, shot k: Int?, in storyboard: Storyboard) -> Result<(shot: String, board: Breakdown.Board), Placing.Refusal> {
        guard let k, storyboard.boards.indices.contains(k) else {
            return .failure(Placing.Refusal(message: "The playhead is in no shot: put it in the shot whose board frame to set"))
        }
        let board = storyboard.boards[k]
        if !board.kind.drawn {
            return .failure(Placing.Refusal(message: "`\(board.name)` is a \(board.kind.rawValue) shot, whose board is its card: it has no frame to set"))
        }
        if board.broken != nil {
            return .failure(Placing.Refusal(message: "`\(board.name)`'s cue lands on no word, so it holds no frame to set"))
        }
        let own = Double(frame) / fps - board.start
        if let marker = board.markers.min(by: { abs($0.time - own) < abs($1.time - own) }), abs(marker.time - own) <= 0.5 / fps {
            return .success((board.name, .marker(marker.name)))
        }
        return .success((board.name, .seconds(written(own, length: board.length))))
    }

    /// The frame a pointer `share` of the way across a board's picture scrubs to, from 0 at its left to 1 at its right,
    /// among `frames`, the frames the shot holds.
    public static func frame(atShare share: Double, of frames: Range<Int>) -> Int? {
        guard !frames.isEmpty else { return nil }
        let k = Int((min(max(share, 0), 1) * Double(frames.count)).rounded(.down))
        return frames.lowerBound + min(k, frames.count - 1)
    }
}

/// What the Storyboard's gestures ask of the Breakdown tab's edits: the place a board dropped between two others
/// takes its shot to, and the word a click between two words of a caption splits its shot on.
public enum StoryboardGestures {
    /// The place, from 0, a board at place `from` takes when dropped in gap `gap`, from 0 before the first board to
    /// `count` after the last; nil where it would stand where it stands, dropped either side of itself.
    public static func place(moving from: Int, toGap gap: Int, count: Int) -> Int? {
        guard (0..<count).contains(from), (0...count).contains(gap) else { return nil }
        let to = gap > from ? gap - 1 : gap
        return to == from ? nil : to
    }

    /// Where each word starts in a caption's words as a board writes them, `“` and the words joined by spaces and
    /// `”`, in UTF-16 offsets.
    public static func starts(of words: [String]) -> [Int] {
        var at = 1, out: [Int] = []
        for word in words {
            out.append(at)
            at += word.utf16.count + 1
        }
        return out
    }

    /// The word a click at insertion point `index` of the caption's words splits the shot before: where the point
    /// stands either side of the space between two words, the second of them. Nil on a word, before the first and
    /// after the last, since the shot starts on its first word already.
    public static func word(splittingAt index: Int, words: [String]) -> Int? {
        let starts = starts(of: words)
        guard starts.count > 1 else { return nil }
        return (1..<starts.count).first { index == starts[$0] || index == starts[$0] - 1 }
    }
}
