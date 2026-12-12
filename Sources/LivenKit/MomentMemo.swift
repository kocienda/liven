import CoreGraphics
import Foundation
import LivenEngine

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
    /// Each moving param's value in the pass (`Scene.paramValue`).
    var params: [ParamKey: Bingo.Value] = [:]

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

/// Each time-reading `let`'s value by its scope's token (`FrameLets`), its name, the exact time and whether the pass
/// is strict, kept for one pass on one thread: one frame of `sweepFrames`, one `paint`, one rest-pose chunk, one
/// layout or one run of acts. Such a `let` reads nothing but `t` and what a kept `let` may, so within its scope its
/// value is a function of the time: worked out once for a use at a moment and read by every formula of the use. Kept
/// per thread, so frames drawn at once never share it or wait on it, and dropped at the pass's end. Only a value
/// worked out is kept; a failure is the read's, at every read, in its own words.
final class FrameLetMemo {
    struct Key: Hashable {
        /// The scope's token: every copy of one use's scope carries it, and no other scope.
        let lets: ObjectIdentifier
        let name: Bingo.Symbol
        /// The time, by its bits: a value is kept for that exact time and no other.
        let t: UInt64
        /// A strict pass and a draw read a beat a host did not give through different `missing`s.
        let strict: Bool
        /// The use group whose moving params the `let` may read (`Bingo.Now.use`), -1 for none: uses that share one
        /// scope's token share no value of a param that moves.
        var use: Int = -1
    }

    var values: [Key: Bingo.Value] = [:]

    /// A moving param's value in the pass, by its scene and the key `MomentMemo` keeps it by.
    struct ParamKey: Hashable {
        let scene: ObjectIdentifier
        let key: MomentMemo.ParamKey
    }

    /// Each moving param's value in the pass (`Scene.paramValue`), for a scene with no `MomentMemo`: a function of
    /// the use, the name and the time within a pass, as a time-reading `let` is.
    var params: [ParamKey: Bingo.Value] = [:]
    /// Every token a key was made from, held for the pass so none is freed and its identifier given to another.
    private var tokens: [ObjectIdentifier: FrameLets] = [:]
    /// The stamps of the `let`s of the formula being worked out now, its scene's time and its own (`LetStamps`):
    /// set by the scene around one formula and put back after it.
    var stamps: LetStamps?
    var stampTime: Double = 0
    var stampLocal: UInt64 = 0
    /// Each use's row of the flat program in the pass (`Bingo.Compiled.Row`), by the program, the use and strictness.
    var flatRows: [Bingo.Compiled.RowKey: Bingo.Compiled.Row] = [:]

    func hold(_ lets: FrameLets) {
        let id = ObjectIdentifier(lets)
        if tokens[id] == nil { tokens[id] = lets }
    }

    private static let slot = "liven.frame-let-memo"

    /// The memo of the pass this thread is in; nil outside one.
    static var current: FrameLetMemo? { Thread.current.threadDictionary[slot] as? FrameLetMemo }

    /// Runs `body` with a memo installed when `on`, a fresh one unless the thread is already in a pass, whose memo it
    /// shares; with nothing installed when not `on`.
    static func during<T>(_ on: Bool, _ body: () throws -> T) rethrows -> T {
        let dictionary = Thread.current.threadDictionary
        let outer = dictionary[slot]
        if on {
            if outer != nil { return try body() }
            dictionary[slot] = FrameLetMemo()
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

    struct RowKey: Hashable {
        let scene: ObjectIdentifier
        let frame: Int
    }

    /// The sweep's row of each frame the pass has asked of a scene (`Scene.sweptRow`), nil inside where the sweep
    /// had not reached it: fetched under the scene's lock once in the pass, and read with no lock after.
    var rows: [RowKey: SweptFrame?] = [:]

    /// The row of `frame` in the scene `scene`, from `fetch` the first time the pass asks.
    func row(of scene: ObjectIdentifier, frame: Int, fetch: () -> SweptFrame?) -> SweptFrame? {
        let key = RowKey(scene: scene, frame: frame)
        if let known = rows[key] { return known }
        let row = fetch()
        rows[key] = .some(row)
        return row
    }

    struct FrameKey: Hashable {
        let scene: ObjectIdentifier
        let thing: Scene.Target
        let t: UInt64
    }

    /// Each thing's pose in the frame as `Scene.framePose` answered it in the pass, by thing and exact time; nil inside
    /// while the thing is not in the frame. Used only by a scene that keeps frames (`Scene.keepsFrames`).
    var frame: [FrameKey: (Scene.Pose, Double?)?] = [:]

    /// Each group's standing in the world as the pass has worked it out (`World.swift`), by group and exact time.
    var worlds: [FrameKey: Transform3] = [:]

    /// Each use in depth's joints in the world as the pass has worked them out (`Scene.skeleton(of:at:)`), by use and
    /// exact time; nil inside while the use is not in the frame.
    var skeletons: [FrameKey: Scene.SkeletonPose?] = [:]

    struct ReadKey: Hashable {
        let scene: ObjectIdentifier
        /// `at`, `size`, `tilt`, `along`, `heading` or `length`.
        let what: String
        let thing: Scene.Target
        /// The group whose space the answer is taken into; nil for the frame's.
        let parent: Int?
        let t: UInt64
        /// The share an `along` or `heading` reads, by its bits.
        let share: UInt64?
        let moment: Bool
    }

    /// Each reader's answer in the pass: a function of the thing read, the space it is answered in, the time, the
    /// share and whether a moment reads it. A refusal is thrown and never kept.
    var reads: [ReadKey: Bingo.Value] = [:]

    struct MeasureKey: Hashable {
        let scene: ObjectIdentifier
        let shape: Int
        let t: UInt64
    }

    /// Each shape's outline measured along its length in the pass (`Scene.outlineMeasure`), by shape and exact time.
    var measures: [MeasureKey: PathMeasure] = [:]

    /// Each union read only as a clip, combined in the pass for what reads its outline (`Scene.clipOnlyOutline`), by
    /// shape and exact time.
    var unions: [MeasureKey: CGPath] = [:]

    struct PartsKey: Hashable {
        let scene: ObjectIdentifier
        let shape: Int
        let t: UInt64
        let wobbled: Bool
    }

    /// What each clip covers in the pass (`Scene.clipParts`), by clip, exact time and whether it is bent by its
    /// hand; nil inside while the clip is not in the frame.
    var parts: [PartsKey: [(path: CGPath, rule: CGPathFillRule, shape: Int)]?] = [:]

    struct CameraKey: Hashable {
        let scene: ObjectIdentifier
        let t: UInt64
    }

    /// The values of the camera that sees the frame at each exact time in the pass, of a camera whose formulas read
    /// the scene (`Scene.cameraValues`).
    var cameras: [CameraKey: CameraTrack.Values] = [:]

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

    /// Runs `body` with a memo of its own installed, the one there before put back after: a pass that must not share
    /// what an outer pass kept, as each frame of the load's sweep is.
    static func fresh<T>(_ body: () throws -> T) rethrows -> T {
        let dictionary = Thread.current.threadDictionary
        let outer = dictionary[slot]
        dictionary[slot] = PoseMemo()
        defer { dictionary[slot] = outer }
        return try body()
    }
}
