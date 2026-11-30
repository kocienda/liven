// The take's time and the video's. A breakdown's `length` shots add time the take does not have, so everything after
// one is later in the video than the words file says. Wherever the app puts a word or the take on the timeline it goes
// through this map, made from the engine's own gaps; for any other scene the two times are one and the map changes
// nothing.

import Foundation
import LivenKit

public struct TakeMap: Equatable, Sendable {
    /// The stretches of the video the take has no time for, in the video's order.
    public let gaps: [Breakdown.Gap]
    /// Where the video ends, for a breakdown.
    public let end: Double?

    /// The map of a breakdown; the identity for a scene with none.
    public init(_ breakdown: Breakdown?) {
        gaps = breakdown?.gaps ?? []
        end = breakdown?.shots.last?.end
    }

    /// Whether the take's time is the video's everywhere.
    public var isIdentity: Bool { gaps.isEmpty }

    /// A time of the take as a time of the video: later by every gap inserted at or before it.
    public func video(take x: Double) -> Double {
        x + gaps.filter { $0.take <= x }.reduce(0) { $0 + $1.length }
    }

    /// The time of the video at which a stretch of the take ending at `x` ends: later by every gap inserted before
    /// it, and not by one inserted at it, which begins where the stretch ends. A word that ends where a shot adds
    /// time ends before that time, not after it.
    public func video(takeEnd x: Double) -> Double {
        x + gaps.filter { $0.take < x }.reduce(0) { $0 + $1.length }
    }

    /// A time of the video as a time of the take: nil inside a gap, where the take has no time, else earlier by every
    /// gap that has ended. A gap that runs to the video's end has nothing after it, so a time at or past that end,
    /// as a scene's last frame may be, is still inside it.
    public func take(video t: Double) -> Double? {
        if let end, let last = gaps.last, last.start + last.length >= end - 1e-9, t >= last.start { return nil }
        var out = t
        for gap in gaps {
            if t >= gap.start && t < gap.start + gap.length { return nil }
            if gap.start + gap.length <= t { out -= gap.length }
        }
        return out
    }

    /// The take's time at which the next gap begins, past `x` of the take; nil where none follows.
    public func nextGap(afterTake x: Double) -> Double? {
        gaps.map(\.take).filter { $0 > x }.min()
    }
}
