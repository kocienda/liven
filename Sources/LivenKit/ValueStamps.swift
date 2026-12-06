import Foundation

/// When a kept value was last worked out for, as a function of the time alone: any frame is drawn alone, on any
/// thread and in any order, so "since what it read last changed" is the quiet span its time falls in, and never a
/// history of the frames drawn. A value with no stirs is one for the `whole` movie; one whose stirs leave quiet
/// spans is one for each `span`, numbered as `ChangeSpans` numbers them; and at a time inside a stir, or for a value
/// that stirs the whole movie, it is that `moment`'s alone, the time by its bits. A value is worked out once for a
/// stamp.
enum ValueStamp: Hashable {
    case whole
    case span(Int)
    case moment(UInt64)

    /// Whether a value of this stamp outlives the pass it was worked out in.
    var outlivesPass: Bool {
        if case .moment = self { return false }
        return true
    }
}

extension ChangeSpans {
    /// The stamp of a value with these stirs at `t`.
    func stamp(at t: Double) -> ValueStamp {
        if whole { return .moment(t.bitPattern) }
        if stirs.isEmpty { return .whole }
        if let k = span(at: t) { return .span(k) }
        return .moment(t.bitPattern)
    }
}

extension Scene {
    /// One formula of one thing: the thing, its key's index in `Scene.frameKeys` and the link of the key's chain.
    struct ValueKey: Hashable {
        let thing: Target
        let key: Int
        let link: Int
    }

    /// The `let`s one use's formulas keep for a moment: the scope's token and the use's group.
    struct LetSpansKey: Hashable {
        let lets: ObjectIdentifier
        let use: Int
    }

    /// What a formula's value is kept under past a pass: the formula, whose value it is, the stamp, and whether it
    /// was worked out strictly, since the load's strict pass and a draw read a beat a host did not give differently.
    struct StampedKey: Hashable {
        /// The formula kept (`Bingo.Kept.id`).
        let kept: Int
        let owner: Owner
        let stamp: ValueStamp
        let strict: Bool
        /// A formula that reads other things, worked out in another moment, whose readers read as a moment does.
        let moment: Bool

        enum Owner: Hashable {
            /// Every thing that rests throughout and holds the formula, by the `pose` and `place` it gives it: with
            /// those the same the value is too, so a rig is worked out once for every use that gives it the same params.
            case shared(pose: Bits, place: Bits?)
            /// One thing's link, whose `pose` may differ from frame to frame: its last value for the stamp, held with
            /// the `pose` and `place` it read.
            case thing(Target, key: Int, link: Int)
        }
    }

    /// A formula's value as kept: with the `pose` and the `place` it was worked out from where it reads them, nil
    /// where it does not, and it is good for any.
    typealias Stamped = (pose: Bingo.Value?, place: Bingo.Value?, value: Bingo.Value)

    /// The stamp of the value of `kept`, the link `link` of the `key` chain of the thing `thing`, at scene time `t`.
    /// A still formula's is `whole`; one that reads the clock is each moment's own, as is every other until the
    /// table is made and wherever the load keeps no frames.
    func stamp(of kept: Bingo.Kept, thing: Target, key: Int, link: Int, at t: Double) -> ValueStamp {
        if kept.still { return .whole }
        guard keepsFrames, !kept.readsClock, let spans = valueSpans else { return .moment(t.bitPattern) }
        guard let own = spans[ValueKey(thing: thing, key: key, link: link)] else { return .whole }
        return own.stamp(at: t)
    }

}

/// The `let`s one use keeps for a moment whose values may outlive a pass: each one's stirs, the params it reads, and
/// the scene's table they are kept in. Made once a load; set on the pass's `FrameLetMemo` for the length of each
/// formula of the use that reads a moving param, and read there by `Bingo.Context` only for that scope's token, that
/// use and that very time, so no moment and no other thing's formula takes them.
final class LetStamps {
    let spans: [Bingo.Symbol: ChangeSpans]
    let store: FrameLetMemo.Store
    private(set) var lets = ObjectIdentifier(LetStamps.self)
    private(set) var use = -1

    init(spans: [Bingo.Symbol: ChangeSpans], store: FrameLetMemo.Store) {
        self.spans = spans
        self.store = store
    }

    /// Says which scope's token and which use these are, from the key they are kept under.
    func place(_ key: Scene.LetSpansKey) {
        lets = key.lets
        use = key.use
    }
}

extension FrameLetMemo {
    /// What a `let`'s value is kept under past a pass, in its scene: as `Key`, with the stamp in the time's place.
    struct StampedKey: Hashable {
        let lets: ObjectIdentifier
        let name: Bingo.Symbol
        let use: Int
        let stamp: ValueStamp
        let strict: Bool
    }

    /// A scene's `let`s kept past a pass, each with its scope's token, held so its identifier is given to no other.
    typealias Store = CastMembers.Striped<StampedKey, (lets: FrameLets, value: Bingo.Value)>
}
