// The narration's take played with the scene. The take starts at the scene's time zero, as its words' times do, so the
// take's time at a frame is that frame's time. While the take plays, its own clock is the scene's: the frame shown is
// the one for the time the take has played since Play, so the picture cannot drift from the sound, and a frame not
// drawn in time is skipped, never the sound held. Past the take's end, or with no take, the wall clock goes on as
// before. Settings ▸ Timeline mutes it.
import Foundation

public struct SoundClock: Equatable {
    /// The scene's clock from Play.
    public let clock: PlayClock
    /// The take's time at Play, or nil where the take was not started: muted, none, or Play was past its end.
    public let takeStart: Double?

    public init(clock: PlayClock, takeStart: Double?) {
        self.clock = clock
        self.takeStart = takeStart
    }

    /// The take's time at frame `f`, or nil past the take's end, where there is nothing left to play.
    public static func takeTime(of f: Int, in timeline: Timeline, takeLength: Double) -> Double? {
        let t = timeline.time(of: f)
        return t < takeLength ? t : nil
    }

    /// The seconds since Play the scene is at: the take's played time since it started while it is playing, the
    /// wall clock's otherwise.
    public func elapsed(takeTime: Double?, wall: Double) -> Double {
        if let takeTime, let takeStart { return takeTime - takeStart }
        return wall
    }

    /// The frame to show, and whether playing has ended.
    public func frame(takeTime: Double?, wall: Double) -> (frame: Int, ended: Bool) {
        clock.frame(elapsed: elapsed(takeTime: takeTime, wall: wall))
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
