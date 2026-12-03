// The narration's take played with the scene. The take starts at the scene's time zero, as its words' times do, so the
// take's time at a frame is that frame's time, but in a movie with shots, where a shot may add time the take does not have:
// there the two are apart by a `TakeMap`, and the take is silent across the added time. While the take plays, its own
// clock is the scene's: the frame shown is the one for the time the take has played since Play, so the picture cannot
// drift from the sound, and a frame not drawn in time is skipped, never the sound held. Past the take's end, across
// added time, or with no take, the wall clock goes on as before. Settings ▸ Timeline mutes it.
import Foundation

public struct SoundClock: Equatable {
    /// The scene's clock from Play.
    public let clock: PlayClock
    /// The take's time at Play, or nil where the take was not started: muted, none, or Play was past its end.
    public let takeStart: Double?
    /// The take's time and the video's; the identity for a scene whose shots add no time.
    public let map: TakeMap

    public init(clock: PlayClock, takeStart: Double?, map: TakeMap = TakeMap(nil)) {
        self.clock = clock
        self.takeStart = takeStart
        self.map = map
    }

    /// The take's time at frame `f`, or nil where there is nothing to play: in time a shot adds, and past the take's
    /// end.
    public static func takeTime(of f: Int, in timeline: Timeline, takeLength: Double, map: TakeMap = TakeMap(nil)) -> Double? {
        guard let t = map.take(video: timeline.time(of: f)), t < takeLength else { return nil }
        return t
    }

    /// The seconds since Play the scene is at: the video's time the take has played through since it started while
    /// it is playing, the wall clock's otherwise.
    public func elapsed(takeTime: Double?, wall: Double) -> Double {
        if let takeTime, let takeStart { return map.video(take: takeTime) - map.video(take: takeStart) }
        return wall
    }

    /// The frame to show, and whether playing has ended.
    public func frame(takeTime: Double?, wall: Double) -> (frame: Int, ended: Bool) {
        clock.frame(elapsed: elapsed(takeTime: takeTime, wall: wall))
    }

    /// What the window must do at a look at the clock, beside showing the frame.
    public enum Turn: Equatable {
        /// Nothing: the clock it has goes on.
        case carryOn
        /// The take has reached time a shot adds: stop it and run the wall clock from `frame`, the first of that time.
        case intoGap(frame: Int)
        /// The added time is over: start the take again at the playhead.
        case outOfGap
    }

    /// Whether the clock must be set again, as it is at the loop's wrap. While the take is `sounding` and its time
    /// has come to where a shot adds time, the take stops there and the wall clock runs across the added time; and
    /// a clock started in added time, with no take playing, starts the take once the `playhead` is past it.
    public func turn(playhead: Int, takeTime: Double?, sounding: Bool) -> Turn {
        guard !map.isIdentity else { return .carryOn }
        let timeline = clock.timeline
        if sounding, let takeTime, let takeStart {
            guard let gap = map.gaps.first(where: { $0.take > takeStart && $0.take <= takeTime }) else { return .carryOn }
            return .intoGap(frame: timeline.clamp(Int(((gap.start - 1e-9) * timeline.fps).rounded(.up))))
        }
        if takeStart == nil, map.take(video: timeline.time(of: clock.start)) == nil, map.take(video: timeline.time(of: playhead)) != nil {
            return .outOfGap
        }
        return .carryOn
    }
}

/// Whether the narration's take plays with the scene, for every window.
extension Settings {
    static let narrationMutedKey = "NarrationMuted"

    /// True where Settings ▸ Timeline mutes the take; it plays until muted.
    public var narrationMuted: Bool {
        get { defaults.bool(forKey: Self.narrationMutedKey) }
        nonmutating set { defaults.set(newValue, forKey: Self.narrationMutedKey) }
    }
}
