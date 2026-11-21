// Onion skin: while the scene is paused, the frames around the playhead drawn as ghosts behind the frame on screen,
// tinted one way for before and another for after. Which frames they are is counted here: `count` on each side (1 to
// 5) every `step` frames, nearest first, inside the scene. They are drawn from the same drawing without its ground,
// so a hidden thing is not ghosted; the frame on screen is drawn once more without its ground to stand over them, so
// the ghosts are behind its things and in front of its ground. The window asks for these after the frame it wants and
// before the cache's frames ahead (`FrameScheduler`), so scrubbing never waits on a ghost, and none while playing.

import Foundation

public enum OnionSkin {
    /// How many ghosts each side may have, and the count and step a window starts with.
    public static let counts = 1...5
    public static let defaultCount = 2
    public static let defaultStep = 1

    /// The ghost frames at frame `f`: before it and after it, nearest first, every `step` frames, `count` a side, the
    /// ones past the scene's ends left out.
    public static func ghosts(at f: Int, in timeline: Timeline, count: Int, step: Int) -> (before: [Int], after: [Int]) {
        let n = min(max(count, counts.lowerBound), counts.upperBound), s = max(step, 1)
        let p = timeline.clamp(f)
        let before = (1...n).map { p - $0 * s }.filter { $0 >= 0 }
        let after = (1...n).map { p + $0 * s }.filter { $0 <= timeline.last }
        return (before, after)
    }

    /// What is drawn without the ground for frame `f`, in the order it is asked for: `f` itself, to stand over the
    /// ghosts, then the ghosts nearest first, before and after in turn.
    public static func frames(at f: Int, in timeline: Timeline, count: Int, step: Int) -> [Int] {
        let (before, after) = ghosts(at: f, in: timeline, count: count, step: step)
        var out = [timeline.clamp(f)]
        for i in 0..<max(before.count, after.count) {
            if i < before.count { out.append(before[i]) }
            if i < after.count { out.append(after[i]) }
        }
        return out
    }

    /// How strongly a ghost `distance` places from the frame shows, the nearest the most.
    public static func alpha(_ distance: Int, of count: Int) -> Double {
        let n = Double(min(max(count, counts.lowerBound), counts.upperBound))
        return 0.45 * (n + 1 - Double(min(max(distance, 1), Int(n)))) / n
    }
}

public extension Settings {
    private static var countKey: String { "OnionSkinCount" }
    private static var stepKey: String { "OnionSkinStep" }

    /// The ghosts a side onion skin draws, 1 to 5; 2 until it is set.
    var onionCount: Int {
        get { (defaults.object(forKey: Self.countKey) as? Int).map { min(max($0, OnionSkin.counts.lowerBound), OnionSkin.counts.upperBound) } ?? OnionSkin.defaultCount }
        nonmutating set { defaults.set(min(max(newValue, OnionSkin.counts.lowerBound), OnionSkin.counts.upperBound), forKey: Self.countKey) }
    }

    /// How many frames apart the ghosts are, at least 1; 1 until it is set.
    var onionStep: Int {
        get { (defaults.object(forKey: Self.stepKey) as? Int).map { max($0, 1) } ?? OnionSkin.defaultStep }
        nonmutating set { defaults.set(max(newValue, 1), forKey: Self.stepKey) }
    }
}
