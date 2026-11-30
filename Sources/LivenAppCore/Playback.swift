// Playback without a window: which frame a time shows, where a clock started at a frame has got to, which frames a
// cache keeps, and which frame to draw next. The window drives these; the tests drive them with numbers.

import Foundation

/// A scene's frames on its clock: frame `f` is drawn for the time `f / fps`, and the frames run `0 ... last`.
public struct Timeline: Equatable {
    public let fps: Double
    public let frames: Int

    public init(fps: Double, frames: Int) {
        self.fps = fps
        self.frames = max(frames, 1)
    }

    public var last: Int { frames - 1 }

    /// The frame showing at `time`: the last one whose time has come, kept inside the scene.
    public func frame(at time: Double) -> Int {
        clamp(Int((time * fps + 1e-9).rounded(.down)))
    }

    /// The time frame `f` is drawn for.
    public func time(of f: Int) -> Double { Double(clamp(f)) / fps }

    /// `f` moved `by` frames, stopping at the first and the last.
    public func step(_ f: Int, by: Int) -> Int { clamp(f + by) }

    public func clamp(_ f: Int) -> Int { min(max(f, 0), last) }
}

/// A clock started when play was pressed, at frame `start`. The frame it shows is the one for the time elapsed since,
/// whatever was drawn in between. With a `range` it plays inside those frames alone, a shot's, and starts inside them.
public struct PlayClock: Equatable {
    public let timeline: Timeline
    public let start: Int
    public let loop: Bool
    /// The frames it plays inside, where it is held to some: nil plays the whole scene.
    public let range: ClosedRange<Int>?

    public init(timeline: Timeline, start: Int, loop: Bool, range: ClosedRange<Int>? = nil) {
        self.timeline = timeline
        self.loop = loop
        let held = range.map { timeline.clamp($0.lowerBound)...timeline.clamp($0.upperBound) }
        self.range = held
        self.start = held.map { min(max(start, $0.lowerBound), $0.upperBound) } ?? timeline.clamp(start)
    }

    /// The frames it plays: its range's, else every frame of the scene.
    public var span: ClosedRange<Int> { range ?? 0...timeline.last }

    /// The frame `elapsed` seconds after play, and whether playing has ended: without `loop` it stops on the last
    /// frame it plays; with it, the frame after the last is the first.
    public func frame(elapsed: Double) -> (frame: Int, ended: Bool) {
        let f = start + Int((max(elapsed, 0) * timeline.fps + 1e-9).rounded(.down))
        let span = span
        if f <= span.upperBound { return (f, false) }
        if loop { return (span.lowerBound + (f - span.lowerBound) % span.count, false) }
        return (span.upperBound, true)
    }
}

/// Drawn frames kept around the playhead, bounded by bytes. Distance is counted forward from the playhead and wraps
/// at the end, so the frames just behind it, which a playing scene reaches last, are the first to go.
public struct FrameCache<Image> {
    /// The most bytes the frames held may take together.
    public let limit: Int
    public let frames: Int
    private var entries: [Int: (image: Image, bytes: Int)] = [:]
    public private(set) var bytes = 0

    public init(limit: Int, frames: Int) {
        self.limit = limit
        self.frames = max(frames, 1)
    }

    public subscript(f: Int) -> Image? { entries[f]?.image }
    public var held: Set<Int> { Set(entries.keys) }

    /// How far ahead of `playhead` frame `f` comes, playing forward and wrapping at the end.
    public func ahead(_ f: Int, of playhead: Int) -> Int {
        ((f - playhead) % frames + frames) % frames
    }

    private func farthest(from playhead: Int) -> Int? {
        entries.keys.max { ahead($0, of: playhead) < ahead($1, of: playhead) }
    }

    /// Keeps `image` as frame `f` if it fits, letting go of the frames farthest ahead of `playhead` to make room.
    /// A frame that would itself be the farthest is not kept. Answers whether it was.
    @discardableResult
    public mutating func insert(_ image: Image, bytes size: Int, frame f: Int, playhead: Int) -> Bool {
        if entries[f] != nil { return true }
        guard size <= limit else { return false }
        while bytes + size > limit {
            guard let far = farthest(from: playhead), ahead(far, of: playhead) > ahead(f, of: playhead) else { return false }
            bytes -= entries.removeValue(forKey: far)!.bytes
        }
        entries[f] = (image, size)
        bytes += size
        return true
    }

    /// The next frame worth drawing before it is asked for: the nearest ahead of `playhead` not held, while there is
    /// room for one more of `size` bytes or a frame held is farther ahead than it. None when the cache is as good as
    /// it can be.
    public func nextToFill(playhead: Int, size: Int) -> Int? {
        guard size <= limit else { return nil }
        let far = farthest(from: playhead).map { ahead($0, of: playhead) } ?? -1
        for d in 0..<frames {
            let f = (playhead + d) % frames
            guard entries[f] == nil else { continue }
            return bytes + size <= limit || d < far ? f : nil
        }
        return nil
    }

    /// Up to `count` frames worth drawing at once before they are asked for: the nearest ahead of `playhead` that
    /// are neither held nor in `busy`, the frames already being drawn, each while there is room for it beside
    /// those or a frame held is farther ahead than it. With no `busy` and a `count` of 1 it is `nextToFill`.
    public func toFill(playhead: Int, size: Int, busy: Set<Int>, count: Int) -> [Int] {
        guard size <= limit, count > 0 else { return [] }
        let far = farthest(from: playhead).map { ahead($0, of: playhead) } ?? -1
        var out: [Int] = [], coming = 0
        for d in 0..<frames {
            let f = (playhead + d) % frames
            guard entries[f] == nil else { continue }
            if busy.contains(f) {
                coming += size
                continue
            }
            guard bytes + coming + size <= limit || d < far else { break }
            out.append(f)
            coming += size
            if out.count == count { break }
        }
        return out
    }

    public mutating func removeAll() {
        entries.removeAll()
        bytes = 0
    }
}

/// Which frame to draw next, with at most one draw in flight. The screen asks for frames (`want`), and draws for
/// frames nobody asked for fill the cache between them. A draw that finishes after the screen has asked for a later
/// frame is still shown, and the next draw is for the frame asked for last, so a scene too heavy to draw at its rate
/// skips frames rather than playing slow. While paused, onion skin's ghosts come after the frame asked for and before
/// the cache's fill; none is drawn while playing.
public struct FrameScheduler: Equatable {
    /// The frame being drawn.
    public private(set) var inFlight: Int?
    /// The frame the screen asked for and is not yet showing.
    public private(set) var wanted: Int?
    /// Whether the draw in flight is a ghost, drawn without the ground for onion skin.
    public private(set) var ghost = false
    /// Whether the draw in flight was asked for by the screen, rather than drawn ahead to fill the cache.
    private var asked = false

    public init() {}

    /// The screen asks for frame `f`, which it does not have. Answers the frame to start drawing now, if any.
    public mutating func want(_ f: Int) -> Int? {
        wanted = f
        return start(fill: nil)
    }

    /// The screen is showing a frame it already had: nothing it asked for is outstanding, and a draw it asked for
    /// earlier is not to be shown over it.
    public mutating func satisfied() {
        wanted = nil
        asked = false
    }

    /// The draw to start, if none is in flight: the frame the screen wants, else `fill`.
    public mutating func start(fill: Int?) -> Int? {
        start(ghosts: [], playing: false, fill: fill)
    }

    /// The draw to start, if none is in flight: the frame the screen wants, else the first of `ghosts` when not
    /// `playing`, else `fill`.
    public mutating func start(ghosts: [Int], playing: Bool, fill: Int?) -> Int? {
        guard inFlight == nil else { return nil }
        if let w = wanted {
            inFlight = w
            asked = true
            ghost = false
            return w
        }
        if !playing, let g = ghosts.first {
            inFlight = g
            asked = false
            ghost = true
            return g
        }
        if let fill {
            inFlight = fill
            asked = false
            ghost = false
            return fill
        }
        return nil
    }

    /// The draw of frame `f` finished. Answers whether to show it: yes for a frame the screen asked for and has not
    /// since gone past to one it already had.
    public mutating func finished(_ f: Int) -> Bool {
        inFlight = nil
        let show = asked && wanted != nil
        asked = false
        ghost = false
        if wanted == f { wanted = nil }
        return show
    }

    /// Forgets everything, for a drawing replaced under it. A draw still in flight finishes into nothing.
    public mutating func reset() {
        self = FrameScheduler()
    }
}
