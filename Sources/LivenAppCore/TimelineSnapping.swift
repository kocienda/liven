// Where a drag on the timeline snaps: to the times already in the scene, within a few points. The playhead, each beat,
// the end, 0, and the starts and ends of every bar but the one dragged are the times a bar meets; a body drag meets
// one with either of its ends, an end drag with its handle. Where nothing is near, the time is the mouse's, to
// hundredths of a second, as the scenes on hand are written. ⌘ held during the drag suspends snapping. Settings turns
// off the beats, the bars' ends or the playhead as targets, each on its own; 0 and the end, the scene's bounds,
// always snap.

import Foundation
import LivenKit

public enum TimelineSnapping {
    /// How near a time must be to snap to it, in points.
    public static let reach = 6.0

    /// Which of the scene's times a drag snaps to, beside 0 and the end, which it always does.
    public struct Kinds: Equatable, Sendable {
        /// Each beat.
        public var beats: Bool
        /// The starts and ends of the bars: the acts, and the arrivals and leavings.
        public var acts: Bool
        /// The playhead.
        public var playhead: Bool

        public init(beats: Bool = true, acts: Bool = true, playhead: Bool = true) {
            self.beats = beats
            self.acts = acts
            self.playhead = playhead
        }

        /// Every kind: what a drag snaps to until Settings says otherwise.
        public static let all = Kinds()
    }

    /// The times a drag snaps to: 0, the end, and those of `kinds`: the playhead, each beat, and every bar's start
    /// and end but the part's own; sorted, each once. A blink's spell that never ends gives no end.
    public static func targets(rows: [TimelineRow], beats: [SceneSchedule.Beat], playhead: Double, end: Double,
                               except part: TimelinePart?, kinds: Kinds = .all) -> [Double] {
        var times = [0, end]
        if kinds.playhead { times.append(playhead) }
        if kinds.beats { times += beats.map(\.time) }
        for row in rows where kinds.acts {
            for bar in row.bars + row.gates where part?.names(bar, on: row) != true {
                times.append(bar.start)
                times.append(bar.end)
            }
        }
        return Array(Set(times.filter(\.isFinite))).sorted()
    }

    /// A time snapped: the nearest target within `within` seconds, and it as the guide; else the time to hundredths,
    /// with no guide.
    public static func time(_ t: Double, to targets: [Double], within: Double) -> (time: Double, guide: Double?) {
        if let near = nearest(t, in: targets, within: within) { return (near, near) }
        return (hundredths(t), nil)
    }

    /// A bar from `start` to `end` moved by `delta`: the delta that takes whichever of its ends is nearer a target onto
    /// it, with that target as the guide; else the delta to hundredths, with no guide.
    public static func move(start: Double, end: Double, by delta: Double, to targets: [Double], within: Double) -> (delta: Double, guide: Double?) {
        var best: (delta: Double, guide: Double, off: Double)?
        for edge in [start, end] where edge.isFinite {
            guard let near = nearest(edge + delta, in: targets, within: within) else { continue }
            let off = abs(near - (edge + delta))
            if best == nil || off < best!.off { best = (near - edge, near, off) }
        }
        if let best { return (best.delta, best.guide) }
        return (hundredths(delta), nil)
    }

    static func nearest(_ t: Double, in targets: [Double], within: Double) -> Double? {
        let near = targets.min { abs($0 - t) < abs($1 - t) }
        guard let near, abs(near - t) <= within else { return nil }
        return near
    }

    static func hundredths(_ x: Double) -> Double { (x * 100).rounded() / 100 }
}

public extension Settings {
    private static var beatsKey: String { "SnapToBeats" }
    private static var actsKey: String { "SnapToActs" }
    private static var playheadKey: String { "SnapToPlayhead" }

    /// What a timeline drag snaps to: the beats, the bars' ends and the playhead, each on until it is turned off.
    var snapping: TimelineSnapping.Kinds {
        get {
            TimelineSnapping.Kinds(beats: defaults.object(forKey: Self.beatsKey) as? Bool ?? true,
                                   acts: defaults.object(forKey: Self.actsKey) as? Bool ?? true,
                                   playhead: defaults.object(forKey: Self.playheadKey) as? Bool ?? true)
        }
        nonmutating set {
            defaults.set(newValue.beats, forKey: Self.beatsKey)
            defaults.set(newValue.acts, forKey: Self.actsKey)
            defaults.set(newValue.playhead, forKey: Self.playheadKey)
        }
    }
}
