import Foundation
import simd

/// The bones a surface bends by: joints along its axis, each at a share of it, and the place each stretch of surface
/// between two joints is carried to from rest. The stretch after a joint follows that joint's place; across a joint
/// the surface turns by a share of the joint's turn, about the joint, the share running smoothly from none to all of
/// it, so a ring keeps its size through the bend and is turned half of the joint's turn at the joint itself. A
/// vertex's share follows from the `along` of its address, so nothing is written per vertex. The vertex shader bends
/// by this rule (`surface_bent_vertex`), and `place(at:)` is the same rule on the CPU.
///
/// A surface may also carry regions of itself by carriers, each a rigid place from rest. A vertex in such regions
/// holds its shares of at most four carriers, worked out once when its surface is lofted, and is carried to the blend
/// of its axis place and its carriers' places by those shares (`carried(_:along:shares:)`); one with no share is bent
/// by the axis alone.
public struct SurfaceBones: Equatable, Sendable {
    /// A rigid place of a stretch from rest, in the surface's own space: turned, then moved.
    public struct Place: Equatable, Sendable {
        public var turn: Turn3
        public var move: Direction3

        public init(turn: Turn3 = .none, move: Direction3 = .zero) {
            self.turn = turn
            self.move = move
        }

        public static let rest = Place()

        public func applied(to p: Point3) -> Point3 { Point3(turn.turned(p).vector + move.vector) }

        public func applied(to d: Direction3) -> Direction3 { turn.turned(d) }

        /// `self` after `other`: `other` first.
        public static func * (a: Place, b: Place) -> Place {
            Place(turn: a.turn * b.turn, move: Direction3(a.turn.turned(b.move).vector + a.move.vector))
        }

        public var inverse: Place {
            let back = turn.inverse
            return Place(turn: back, move: Direction3(-back.turned(move).vector))
        }

        /// Whether it is rest, within the tolerance a turn and a move are read to.
        public var isRest: Bool {
            turn.isSame(as: .none, tolerance: SurfaceBones.restTolerance) && simd_length(move.vector) <= SurfaceBones.restTolerance
        }
    }

    /// One joint: the share of the axis it stands at, where it stands at rest, and the place of the stretch after it.
    public struct Joint: Equatable, Sendable {
        public var along: Double
        public var at: Point3
        public var place: Place

        public init(along: Double, at: Point3, place: Place = .rest) {
            self.along = along
            self.at = at
            self.place = place
        }
    }

    /// The place of the stretch before the first joint.
    public var before: Place
    /// 0 to `most`, their shares rising strictly within 0 to 1; none only where the surface carries regions.
    public var joints: [Joint]
    /// How much of the stretch to either side of a joint its turn is spread over, from the joint to the middle of
    /// that stretch: 1 the whole of it, the smoothest; less gathers the turn nearer the joint.
    public var width: Double
    /// Each carrier's place from rest, in the surface's own space, which a vertex's shares index.
    public var carriers: [Place]

    /// The most joints one surface bends by.
    public static let most = 16
    /// The most carriers one surface carries regions by.
    /// 64 rows of 32 bytes are 2 KB, which the painter hands whole by `setVertexBytes`, under its 4 KB; a vertex's share
    /// names its carrier by a byte.
    public static let mostCarriers = 64
    /// What a place is read as rest within.
    static let restTolerance = 1e-9

    public init(before: Place = .rest, joints: [Joint], width: Double = 1, carriers: [Place] = []) throws {
        guard !joints.isEmpty || !carriers.isEmpty else { throw LivenError("a surface bends by at least one joint or carries at least one region") }
        guard joints.count <= Self.most else { throw LivenError("a surface bends by at most \(Self.most) joints, and this one names \(joints.count)") }
        guard carriers.count <= Self.mostCarriers else {
            throw LivenError("a surface carries regions by at most \(Self.mostCarriers) carriers, and this one names \(carriers.count)")
        }
        guard width > 0, width <= 1, width.isFinite else { throw LivenError("a bend's width is a share above 0 and at most 1, not \(width)") }
        var last = -Double.infinity
        for joint in joints {
            guard joint.along >= 0, joint.along <= 1, joint.along > last else {
                throw LivenError("a surface's joints stand at shares of its axis rising from 0 to 1, and \(joint.along) does not")
            }
            last = joint.along
        }
        self.before = before
        self.joints = joints
        self.width = width
        self.carriers = carriers
    }

    /// Whether every stretch and every carrier is at rest, so the surface paints as it was lofted.
    public var atRest: Bool { before.isRest && joints.allSatisfy(\.place.isRest) && carriers.allSatisfy(\.isRest) }

    /// One joint's blend, worked out once: the place of the stretch before it, its turn relative to that and what
    /// the stretch after moves besides, its pivot, and where its blend starts and ends.
    struct Blend {
        var base: Place
        var bend: Turn3
        var bendMove: Direction3
        var pivot: Point3
        var low: Double
        var along: Double
        var high: Double
    }

    var blends: [Blend] {
        joints.indices.map { k in
            let joint = joints[k]
            let base = k == 0 ? before : joints[k - 1].place
            let relative = base.inverse * joint.place
            var q = relative.turn.quaternion
            if q.real < 0 { q = simd_quatd(vector: -q.vector) }
            let bend = Turn3(q)
            // What the relative place does to the pivot past turning about it.
            let bendMove = Direction3(relative.applied(to: joint.at).vector - joint.at.vector)
            let previous = k == 0 ? 0 : joints[k - 1].along, next = k == joints.count - 1 ? 1 : joints[k + 1].along
            let low = joint.along - width * (joint.along - (previous + joint.along) / 2)
            let high = joint.along + width * ((joint.along + next) / 2 - joint.along)
            return Blend(base: base, bend: bend, bendMove: bendMove, pivot: joint.at, low: low, along: joint.along, high: high)
        }
    }

    /// The share of a joint's turn a vertex at `u` takes, from its blend's start to its end: half at the joint,
    /// eased in and out.
    static func share(_ u: Double, low: Double, along: Double, high: Double) -> Double {
        let v: Double
        if u < along {
            v = along > low ? 0.5 * (u - low) / (along - low) : 0
        } else {
            v = high > along ? min(1, 0.5 + 0.5 * (u - along) / (high - along)) : 1
        }
        let c = min(max(v, 0), 1)
        return c * c * (3 - 2 * c)
    }

    /// The share `s` of a turn from none, by the shortest way.
    static func part(of turn: Turn3, _ s: Double) -> Turn3 {
        let q = turn.quaternion
        let l = simd_length(q.imag)
        guard l > 1e-12 else { return .none }
        let half = atan2(l, q.real) * s
        return Turn3(simd_quatd(real: cos(half), imag: q.imag / l * sin(half)))
    }

    /// Where a vertex at `along` is carried from rest: the place of its stretch, or within a joint's blend the place
    /// before it turned by the share of the joint's turn about the joint.
    public func place(at along: Double) -> Place {
        let blends = self.blends
        guard let k = blends.lastIndex(where: { along >= $0.low }) else { return before }
        let b = blends[k]
        let s = Self.share(along, low: b.low, along: b.along, high: b.high)
        let turn = Self.part(of: b.bend, s)
        let local = Place(turn: turn, move: Direction3(b.pivot.vector - turn.turned(b.pivot).vector + s * b.bendMove.vector))
        return b.base * local
    }

    /// A point of the surface at `along`, bent.
    public func bent(_ p: Point3, along: Double) -> Point3 { place(at: along).applied(to: p) }

    /// A normal of the surface at `along`, bent.
    public func bent(_ d: Direction3, along: Double) -> Direction3 { place(at: along).applied(to: d) }

    /// The slots of `shares` that carry: each slot with a share above 0, with its carrier's place.
    func carrying(_ shares: CarriedShare) -> [(share: Double, place: Place)] {
        (0..<CarriedShare.most).compactMap { k in
            let w = Double(shares.share[k])
            guard w > 0 else { return nil }
            let i = Int(shares.index[k])
            precondition(i < carriers.count, "a share names carrier \(i) of \(carriers.count)")
            return (w, carriers[i])
        }
    }

    /// A point of the surface at `along` with its `shares` of the carriers, carried: its axis place and each
    /// carrier's place blended by the shares, `(1 − Σw)·place(at: along)(p) + Σ wᵢ·carriers[i](p)`.
    public func carried(_ p: Point3, along: Double, shares: CarriedShare) -> Point3 {
        let slots = carrying(shares)
        let total = slots.reduce(0) { $0 + $1.share }
        var v = (1 - total) * place(at: along).applied(to: p).vector
        for slot in slots { v += slot.share * slot.place.applied(to: p).vector }
        return Point3(v)
    }

    /// A normal of the surface at `along` with its `shares`, carried by the same blend and made unit again.
    public func carried(_ n: Direction3, along: Double, shares: CarriedShare) -> Direction3 {
        let slots = carrying(shares)
        let total = slots.reduce(0) { $0 + $1.share }
        var v = (1 - total) * place(at: along).applied(to: n).vector
        for slot in slots { v += slot.share * slot.place.applied(to: n).vector }
        let l = simd_length(v)
        return Direction3(l > 1e-12 ? v / l : v)
    }

    /// The rigid place a thing riding the surface whole at `along` with its `shares` takes: the turns of the axis
    /// place and the carriers blended by the shares and made unit, and the move that carries `foot` exactly where
    /// the surface carries it.
    public func place(at along: Double, shares: CarriedShare, foot: Point3) -> Place {
        let axis = place(at: along)
        let slots = carrying(shares)
        let total = slots.reduce(0) { $0 + $1.share }
        let first = axis.turn.quaternion.vector
        var sum = (1 - total) * first
        for slot in slots {
            let q = slot.place.turn.quaternion.vector
            sum += slot.share * (simd_dot(q, first) < 0 ? -q : q)
        }
        let turn = Turn3(simd_quatd(vector: sum))
        return Place(turn: turn, move: Direction3(carried(foot, along: along, shares: shares).vector - turn.turned(foot).vector))
    }

    /// The bones as the shader reads them, one row a joint.
    package var rows: [PaintSurfaceBone] {
        func float(_ q: Turn3) -> SIMD4<Float> { SIMD4(Float(q.quaternion.imag.x), Float(q.quaternion.imag.y), Float(q.quaternion.imag.z), Float(q.quaternion.real)) }
        func float(_ v: SIMD3<Double>) -> SIMD4<Float> { SIMD4(Float(v.x), Float(v.y), Float(v.z), 0) }
        return blends.map { b in
            PaintSurfaceBone(baseTurn: float(b.base.turn), baseMove: float(b.base.move.vector), bend: float(b.bend), bendMove: float(b.bendMove.vector),
                             pivot: float(b.pivot.vector), span: SIMD4(Float(b.low), Float(b.along), Float(b.high), 0))
        }
    }

    /// The carriers as the shader reads them, one row a carrier.
    package var carrierRows: [PaintSurfaceCarrier] {
        carriers.map { c in
            let q = c.turn.quaternion
            return PaintSurfaceCarrier(turn: SIMD4(Float(q.imag.x), Float(q.imag.y), Float(q.imag.z), Float(q.real)),
                                       move: SIMD4(Float(c.move.vector.x), Float(c.move.vector.y), Float(c.move.vector.z), 0))
        }
    }
}

/// One joint of a bent surface as the shaders read it: 96 bytes.
package struct PaintSurfaceBone: Equatable {
    package var baseTurn: SIMD4<Float>
    package var baseMove: SIMD4<Float>
    package var bend: SIMD4<Float>
    package var bendMove: SIMD4<Float>
    package var pivot: SIMD4<Float>
    package var span: SIMD4<Float>
}

/// One carrier of a surface as the shaders read it, its turn and its move: 32 bytes.
package struct PaintSurfaceCarrier: Equatable {
    package var turn: SIMD4<Float>
    package var move: SIMD4<Float>
}
