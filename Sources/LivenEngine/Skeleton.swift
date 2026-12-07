import simd

/// A skeleton: joints, each standing at an offset from its parent's joint and turned there, worked out in the world
/// from a root. It knows nothing of how a member writes it; a reader hands it the offsets and the turns.
///
/// A joint's world is its parent's world, moved by its offset and then turned by its own turn:
/// `world[j] = world[parent] * .move(offset[j]) * .turn(turns[j])`, the root standing in for the parent of a joint
/// with none. So a joint's turn carries everything below it, and its own offset is read in its parent's turned axes.
public struct Skeleton: Equatable, Sendable {
    public struct Joint: Equatable, Sendable {
        /// The joint this one hangs from, by index, which comes before it; nil for one that hangs from the root.
        public var parent: Int?
        /// Where it stands from its parent's joint, in its parent's axes, before its parent's scale.
        public var offset: Direction3

        public init(parent: Int?, offset: Direction3) {
            self.parent = parent
            self.offset = offset
        }
    }

    public let joints: [Joint]

    /// Nil where a joint names a parent that is not before it, so every chain is worked out parents first.
    public init?(joints: [Joint]) {
        for (j, joint) in joints.enumerated() {
            if let p = joint.parent, p < 0 || p >= j { return nil }
        }
        self.joints = joints
    }

    /// Every joint's world, in the joints' order, with `turns[j]` the turn of joint `j` (no turn past the list's end).
    public func worlds(root: Transform3, turns: [Turn3]) -> [Transform3] {
        var worlds: [Transform3] = []
        worlds.reserveCapacity(joints.count)
        for (j, joint) in joints.enumerated() {
            let parent = joint.parent.map { worlds[$0] } ?? root
            let turn = j < turns.count ? turns[j] : .none
            worlds.append(parent * Transform3(turn: turn, move: joint.offset))
        }
        return worlds
    }

    /// Joint `j`'s world before its own turn: its parent's world moved to its place. A reach and a look work from it.
    public func base(of j: Int, root: Transform3, worlds: [Transform3]) -> Transform3 {
        let parent = joints[j].parent.map { worlds[$0] } ?? root
        return parent * .move(joints[j].offset)
    }
}

/// A reach of two bones: an upper and a lower turned so the end of the lower lands on a target, keeping each bone's
/// length, the middle joint bending toward a way given. A leg to a planted foot, an arm to a thing held.
public enum Reach {
    /// How far short of full reach the two bones are held when the target is out of reach, in the bones' units, so
    /// the middle joint keeps a way to bend.
    public static let slack = 0.001

    /// The upper and lower turns that put the end on `target`.
    ///
    /// - `base`: the upper joint's world before its own turn (`Skeleton.base(of:root:worlds:)`); the turns returned
    ///   are in its axes for the upper and in the upper's for the lower, each bone's parent's, as `Skeleton` reads them.
    /// - `upperTurn`, `lowerTurn`: the bones' own turns, from which each is turned the shortest way, so a twist the
    ///   pose gave a bone is kept.
    /// - `lowerOffset`, `endOffset`: the lower joint from the upper and the end from the lower, each in its parent's
    ///   axes: the two bones.
    /// - `target`: in the world. Out of reach, the two straighten toward it, `slack` short; nearer than the two
    ///   bones can fold, the end stops where they fold flat.
    /// - `bend`: the way the middle joint goes, in `base`'s axes; the bend is in the plane holding it and the target.
    public static func solve(base: Transform3, upperTurn: Turn3 = .none, lowerTurn: Turn3 = .none,
                             lowerOffset: Direction3, endOffset: Direction3,
                             target: Point3, bend: Direction3) -> (upper: Turn3, lower: Turn3) {
        let a = lowerOffset.length, b = endOffset.length
        guard a > 0, b > 0, let inverse = base.inverse else { return (upperTurn, lowerTurn) }
        // Everything below is in the base's own space, where the upper joint is the origin.
        let toward = inverse.applied(to: target) ?? .origin
        let current = upperTurn.turned(lowerOffset + lowerTurn.turned(endOffset))
        guard let way = (toward - .origin).unit ?? current.unit else { return (upperTurn, lowerTurn) }
        let reach = (toward - .origin).length
        let d = max(min(max(reach, abs(a - b)), a + b - slack), 1e-12 * (a + b))

        // The way the middle joint bends: `bend` less its part along the target's way; any square way where the two
        // are one.
        var side = bend - way * bend.dot(way)
        if side.unit == nil {
            let least = abs(way.x) <= abs(way.y) && abs(way.x) <= abs(way.z) ? Direction3.right
                : (abs(way.y) <= abs(way.z) ? Direction3.up : Direction3.near)
            side = way.cross(least)
        }
        let n = side.unit ?? .up
        // The angle at the upper joint between the target's way and the upper bone, by the law of cosines.
        let cosine = min(max((a * a + d * d - b * b) / (2 * a * d), -1), 1)
        let angle = acos(cosine)
        let middle = way * (a * cos(angle)) + n * (a * sin(angle))
        let end = way * d

        let upper = Turn3(from: upperTurn.turned(lowerOffset), to: middle) * upperTurn
        let lowerWay = upper.inverse.turned(end - middle)
        let lower = Turn3(from: lowerTurn.turned(endOffset), to: lowerWay) * lowerTurn
        return (upper, lower)
    }
}

/// A look: a part turned so one of its own axes points at a place, another kept as upright as it can be. A head
/// toward what it watches, an eye toward what it sees.
public enum Look {
    /// The part's turn that points `forward` at `toward`, with `up` kept as near its parent's `up` as pointing
    /// allows, then held to `limit` radians from `own`, its turn without the look, by the short way round.
    ///
    /// - `base`: the part's world before its own turn (`Skeleton.base(of:root:worlds:)`); the turn is in its axes.
    /// - `forward`, `up`: the part's own axes; `up` is read in the parent's axes as the upright to keep.
    /// - `toward`: in the world. A target at the joint itself, or straight along `up`, turns the part the shortest
    ///   way from `own` instead.
    public static func turn(base: Transform3, own: Turn3, forward: Direction3, up: Direction3,
                            toward: Point3, limit: Double = .pi) -> Turn3 {
        guard let inverse = base.inverse, let local = inverse.applied(to: toward),
              let v = (local - .origin).unit, let f = forward.unit else { return own }
        var aimed: Turn3
        if let u = (up - f * up.dot(f)).unit, let u2 = (up - v * up.dot(v)).unit {
            // Two frames, the part's own and the aimed one, each its forward, its upright and the third axis.
            let source = simd_double3x3(columns: (f.vector, u.vector, f.cross(u).vector))
            let aimedFrame = simd_double3x3(columns: (v.vector, u2.vector, v.cross(u2).vector))
            aimed = Turn3(simd_quatd(aimedFrame * source.transpose))
        } else {
            aimed = Turn3(from: own.turned(f), to: v) * own
        }
        let angle = (own.inverse * aimed).angle
        if limit >= 0, angle > limit, angle > 0 {
            aimed = own.mixed(with: aimed, by: limit / angle)
        }
        return aimed
    }
}
