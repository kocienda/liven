import Foundation

/// Each `frame` formula's value by thing, key and exact time, kept for one pass on one thread: one `sweepFrames`
/// call or one `paint`, and only for a scene that reads another moment (`Scene.hasMoments`). Within a pass a value
/// is a function of the thing, the key and the time, since the acts are fixed and the bake does not move, so a
/// follower read by many others, now and `ago`, is worked out once. Kept per thread, so frames drawn at once never
/// share it or wait on it; dropped at the pass's end, so no pass sees another bake's values.
///
/// Moments nest without a limit of their own: each is one shifted frame, and Bingo has no recursion, so the depth
/// is bounded by the formula's text. Measured on 20 beads in a chain, the last nesting eight `ago`s, `liven check`
/// in a release build, the sweep of 181 frames over 6 s, each bead standing between where its two before it stood
/// 0.05 s ago: 0.12 s wall, 25 MB resident at most, 13 MB peak footprint, so no cap is needed.
final class MomentMemo {
    struct Key: Hashable {
        /// The thing the formula is on.
        let thing: Scene.Target
        /// The key's index in `Scene.frameKeys`.
        let key: Int
        /// The link of the key's chain, from 0: each link's value is kept on its own.
        let link: Int
        /// The time, by its bits: a value is kept for that exact time and no other.
        let t: UInt64
    }

    var values: [Key: Bingo.Value] = [:]

    private static let slot = "liven.moment-memo"

    /// The memo of the pass this thread is in; nil outside one.
    static var current: MomentMemo? { Thread.current.threadDictionary[slot] as? MomentMemo }

    /// Runs `body` with a memo installed when `on`, a fresh one unless the thread is already in a pass, whose memo
    /// it shares; with nothing installed when not `on`.
    static func during<T>(_ on: Bool, _ body: () throws -> T) rethrows -> T {
        let dictionary = Thread.current.threadDictionary
        let outer = dictionary[slot]
        if on {
            if outer != nil { return try body() }
            dictionary[slot] = MomentMemo()
        } else {
            dictionary.removeObject(forKey: slot)
        }
        defer {
            if let outer { dictionary[slot] = outer } else { dictionary.removeObject(forKey: slot) }
        }
        return try body()
    }
}

/// Each group's pose in the frame by group and exact time, kept for one `paint` on one thread. Every shape asks where
/// each group above it stands, more than once, and a group moved by `frame` formulas works them out at each asking:
/// in a scene of many shapes under such groups that is nearly all of a frame's time. Within a paint the pose is a
/// function of the group and the time, as a formula's value is (`MomentMemo`), so it is worked out once. Kept per
/// thread, so frames drawn at once never share it or wait on it, and dropped when the paint ends.
final class PoseMemo {
    struct Key: Hashable {
        let scene: ObjectIdentifier
        let group: Int
        /// The time, by its bits: a pose is kept for that exact time and no other.
        let t: UInt64
    }

    /// A group's pose as `Scene.framePose` answered it: nil inside while the group is not in the frame.
    var poses: [Key: (Scene.Pose, Double?)?] = [:]

    private static let slot = "liven.pose-memo"

    /// The memo of the paint this thread is in; nil outside one.
    static var current: PoseMemo? { Thread.current.threadDictionary[slot] as? PoseMemo }

    /// Runs `body` with a memo installed, the one already there when the thread is in a paint.
    static func during<T>(_ body: () throws -> T) rethrows -> T {
        let dictionary = Thread.current.threadDictionary
        if dictionary[slot] != nil { return try body() }
        dictionary[slot] = PoseMemo()
        defer { dictionary.removeObject(forKey: slot) }
        return try body()
    }
}
