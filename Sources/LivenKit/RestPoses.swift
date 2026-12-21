import CoreGraphics
import Foundation

/// Every shape's and group's pose from the moment it has stopped, worked out once when the movie is read.
///
/// A thing's **own settle** is the end of its last own stir (`Scene.stirs(of:)`): after it, its pose in its group's
/// space no longer changes. Its **frame settle** is the latest own settle of itself and every group above it: after
/// it, its pose in the frame, its outline there and the widths its lines are drawn at no longer change either. Each
/// is kept from the first moment past its settle, and `Scene.pose`, `framePose`, `frameOutline` and `lineScale`
/// answer from what is kept at any later time. A thing that never stirs settles at `-∞`; one that stirs the whole
/// movie at `+∞`, and nothing of it is kept.
///
/// The second value a pose comes with, how long the thing has been at rest, grows with time even once it has
/// stopped, so it is kept as a landing in the thing's own time and given back as `ownTime − landing`.
final class RestPoses {
    struct Kept {
        let pose: Scene.Pose
        /// `ownTime − since` at the time kept; nil where the pose has no time at rest.
        let landing: Double?
    }

    /// Below this many shapes and groups, the work runs on the calling thread alone, unless `Cores.ignoresFloors`.
    static let parallelThreshold = 2_000

    let shapeOwn: [Double], shapeFrame: [Double], groupOwn: [Double], groupFrame: [Double]
    /// For each mark laid on a mesh as art, the end of the last stir of its flat outline (`Scene.flatArtStirs`): after
    /// it, the art lifted onto the surface no longer changes, however the surface turns.
    let artFlat: [Int: Double]
    /// Kept after the own settle: the pose in its group's space, nil inside where it is not in the frame then; nil
    /// outside where nothing is kept.
    private(set) var shapeLocal: [Kept??], groupLocal: [Kept??]
    /// Kept after the frame settle: the pose in the frame, the outline in the frame (unbent by a hand) and the
    /// widths its lines are drawn at.
    private(set) var shapeInFrame: [Kept??], groupInFrame: [Kept??]
    private(set) var outlines: [(path: CGPath, rule: CGPathFillRule)??]
    private(set) var lineScales: [Scene.LineScale?]

    private init(shapeOwn: [Double], shapeFrame: [Double], groupOwn: [Double], groupFrame: [Double], artFlat: [Int: Double]) {
        self.shapeOwn = shapeOwn
        self.shapeFrame = shapeFrame
        self.groupOwn = groupOwn
        self.groupFrame = groupFrame
        self.artFlat = artFlat
        shapeLocal = Array(repeating: nil, count: shapeOwn.count)
        shapeInFrame = Array(repeating: nil, count: shapeOwn.count)
        outlines = Array(repeating: nil, count: shapeOwn.count)
        lineScales = Array(repeating: nil, count: shapeOwn.count)
        groupLocal = Array(repeating: nil, count: groupOwn.count)
        groupInFrame = Array(repeating: nil, count: groupOwn.count)
    }

    /// The moment a value past `settle` is kept at: the first time past it, and never before the movie starts. Nil
    /// where nothing is kept: a thing that stirs the whole movie, or that settles only at or past `until`.
    static func probe(_ settle: Double, until: Double) -> Double? {
        if settle == -.infinity { return 0 }
        guard settle.isFinite, settle < until else { return nil }
        return max(0, settle.nextUp)
    }

    /// The rest poses of `scene`, worked out across `workers` and installed on it.
    static func make(for scene: Scene, workers: Int) -> RestPoses {
        func settle(_ stirs: [ClosedRange<Double>]?) -> Double {
            guard let stirs else { return .infinity }
            var last = -Double.infinity
            for s in stirs {
                if s.upperBound.isNaN || s.lowerBound.isNaN { return .infinity }
                last = max(last, s.upperBound)
            }
            return last
        }
        // Each thing's stirs read by its place, kept where the load kept them, so no actor is copied out.
        func own(_ x: Scene.Target) -> Double {
            if let kept = scene.thingStirs, let s = kept[x] { return settle(s) }
            return settle(scene.stirs(of: scene.actor(x)))
        }
        let groupOwn = scene.groups.indices.map { own(.group($0)) }
        let shapeOwn = scene.actors.indices.map { own(.shape($0)) }
        // A group's frame settle is the latest own settle up its chain: its own and its parent's frame settle, each
        // group's worked out once. The walk is held to the groups' count, as a chain that loops is no chain.
        var groupFrame = [Double?](repeating: nil, count: scene.groups.count)
        func frameSettle(_ g: Int) -> Double {
            if let known = groupFrame[g] { return known }
            var chain: [Int] = []
            var up: Int? = g
            while let i = up, groupFrame[i] == nil, chain.count <= scene.groups.count {
                chain.append(i)
                up = scene.groups[i].parent
            }
            var latest = up.flatMap { groupFrame[$0] } ?? -Double.infinity
            for i in chain.reversed() {
                latest = max(latest, groupOwn[i])
                groupFrame[i] = latest
            }
            return latest
        }
        let groupFrames = scene.groups.indices.map(frameSettle)
        let shapeFrame = scene.actors.indices.map { n in
            max(shapeOwn[n], scene.actors[n].parent.map(frameSettle) ?? -Double.infinity)
        }
        var artFlat: [Int: Double] = [:]
        for (n, place) in scene.formPlaces where place.isArt {
            artFlat[n] = settle(scene.flatArtStirs(of: scene.actors[n]))
        }
        let rest = RestPoses(shapeOwn: shapeOwn, shapeFrame: shapeFrame, groupOwn: groupOwn, groupFrame: groupFrames, artFlat: artFlat)
        let until = scene.until
        let small = scene.groups.count + scene.actors.count < parallelThreshold && !Cores.ignoresFloors
        let workers = small ? 1 : max(1, workers)

        func kept(_ a: Scene.Actor, _ answer: (Scene.Pose, Double?)?, at t: Double) -> Kept? {
            answer.map { Kept(pose: $0.0, landing: $0.1.map { scene.ownTime(a, t) - $0 }) }
        }

        // The groups first, so the shapes' pass finds each group's pose in the frame kept and maps through it.
        let groups: [(local: Kept??, inFrame: Kept??)] = chunked(scene.groups.count, workers: workers, scene: scene) { i in
            let g = scene.groups[i]
            let local: Kept?? = probe(groupOwn[i], until: until).map { kept(g, scene.pose(g, $0), at: $0) }
            let inFrame: Kept?? = probe(groupFrames[i], until: until).map { kept(g, scene.framePose(g, $0), at: $0) }
            return (local, inFrame)
        }
        rest.groupLocal = groups.map(\.local)
        rest.groupInFrame = groups.map(\.inFrame)
        scene.restPoses = rest

        typealias ShapeRest = (local: Kept??, inFrame: Kept??, outline: (path: CGPath, rule: CGPathFillRule)??, lines: Scene.LineScale?)
        let shapes: [ShapeRest] = chunked(scene.actors.count, workers: workers, scene: scene) { n in
            let a = scene.actors[n]
            let local: Kept?? = probe(shapeOwn[n], until: until).map { kept(a, scene.pose(a, $0), at: $0) }
            guard let t = probe(shapeFrame[n], until: until) else { return (local, nil, nil, nil) }
            let posed = scene.framePose(a, t)
            let outline: (path: CGPath, rule: CGPathFillRule)?? = a.shape is Outlined ? .some(scene.frameOutline(n, t)) : nil
            return (local, .some(kept(a, posed, at: t)), outline, posed.map { scene.lineScale(a, $0.0, t) })
        }
        // One pass unpacks the four columns, each reserved whole.
        var local: [Kept??] = [], inFrame: [Kept??] = []
        var outlines: [(path: CGPath, rule: CGPathFillRule)??] = [], lines: [Scene.LineScale?] = []
        local.reserveCapacity(shapes.count); inFrame.reserveCapacity(shapes.count)
        outlines.reserveCapacity(shapes.count); lines.reserveCapacity(shapes.count)
        for s in shapes {
            local.append(s.local); inFrame.append(s.inFrame); outlines.append(s.outline); lines.append(s.lines)
        }
        rest.shapeLocal = local
        rest.shapeInFrame = inFrame
        rest.outlines = outlines
        rest.lineScales = lines
        return rest
    }

    /// `body` of each index below `count`, in contiguous chunks across `workers`, each as a paint runs it; the
    /// results in index order. Nothing is written where a worker can read it until every worker has returned.
    private static func chunked<T>(_ count: Int, workers: Int, scene: Scene, _ body: (Int) -> T) -> [T] {
        Cores.chunks(count, workers: workers) { range in
            PoseMemo.during { FrameLetMemo.during(scene.keepsFrames) { MomentMemo.during(scene.hasMoments) { range.map(body) } } }
        }.flatMap { $0 }
    }

    /// What is kept of `a`'s pose in its group's space at `t`: nil where nothing is, an inner nil where it is not
    /// in the frame.
    func local(_ a: Scene.Actor, _ t: Double) -> Kept?? {
        local(a.target, t)
    }

    /// `local` of the thing `x`, nil for an actor with no target.
    func local(_ x: Scene.Target?, _ t: Double) -> Kept?? {
        switch x {
        case .shape(let n)?: return t > shapeOwn[n] ? shapeLocal[n] : nil
        case .group(let i)?: return t > groupOwn[i] ? groupLocal[i] : nil
        case nil: return nil
        }
    }

    /// What is kept of `a`'s pose in the frame at `t`, as `local` says.
    func inFrame(_ a: Scene.Actor, _ t: Double) -> Kept?? {
        switch a.target {
        case .shape(let n)?: return t > shapeFrame[n] ? shapeInFrame[n] : nil
        case .group(let i)?: return t > groupFrame[i] ? groupInFrame[i] : nil
        case nil: return nil
        }
    }

    /// What is kept of shape `n`'s outline in the frame at `t`, unbent by a hand.
    func outline(_ n: Int, _ t: Double) -> (path: CGPath, rule: CGPathFillRule)?? {
        t > shapeFrame[n] ? outlines[n] : nil
    }

    /// What is kept of the widths `a`'s lines are drawn at, at `t`.
    func lines(_ a: Scene.Actor, _ t: Double) -> Scene.LineScale? {
        guard case .shape(let n)? = a.target, t > shapeFrame[n] else { return nil }
        return lineScales[n]
    }
}
