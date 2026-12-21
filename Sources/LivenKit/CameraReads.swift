import Foundation

/// A camera whose formulas read where a thing stands in the world: how a read is answered in a draw, the loop of
/// reads through the camera refused when the movie is read, its stirs, and the strict check of its formulas at every
/// frame of its stretch once the things are made.
extension Scene {
    /// The key a camera's track is kept under: its shot's index, or -1 for the movie's.
    static let movieCamera = -1

    /// Each camera track whose formulas read the scene, under its key, in key order.
    var readingCameras: [(key: Int, track: CameraTrack)] {
        if env.shots != nil {
            return shotCameraTracks.keys.sorted().compactMap { k in shotCameraTracks[k]!.readsWorld ? (k, shotCameraTracks[k]!) : nil }
        }
        guard let cameraTrack, cameraTrack.readsWorld else { return [] }
        return [(Scene.movieCamera, cameraTrack)]
    }

    private var workingSlot: String { "liven.camera-working.\(ObjectIdentifier(self).hashValue)" }

    /// Whether this thread is working out this scene's camera's formulas now.
    var workingCamera: Bool { Thread.current.threadDictionary[workingSlot] != nil }

    /// `body` run with this thread marked as working out the camera's formulas, so a read of the camera inside it gives
    /// the camera as its moves alone leave it rather than working them out again.
    func workingOn<T>(_ body: () throws -> T) rethrows -> T {
        let dictionary = Thread.current.threadDictionary, slot = workingSlot
        dictionary[slot] = true
        defer { dictionary.removeObject(forKey: slot) }
        return try body()
    }

    /// How a camera's formula reads the scene at `t`, the movie's time: as a thing at the top of the movie reads it,
    /// in the frame's space, a shot's camera naming its shot's things as they name each other.
    func cameraReading(at t: Double) -> CameraTrack.Reading {
        .scene { [unowned self] r, kept in try self.read(r, for: kept, parent: nil, at: t) }
    }

    /// Whether the skeleton of the use in depth `u` is set down by the camera: a use that stands as a billboard or a
    /// held thing, or one held in a part of such a use. A use on a route, or on a card, takes no camera.
    func skeletonAsksCamera(_ u: Int) -> Bool {
        var use = u, steps = 0
        while let rig = useRigs[use], steps <= groups.count {
            if let holder = rig.holder { use = holder.use; steps += 1; continue }
            if groups[use].route != nil { return false }
            return facesCamera(.group(use))
        }
        return false
    }

    /// Why the read `what` of `name`, the thing `y`, asks for the camera, or nil where it does not: a joint as the
    /// camera sees it, a joint of a skeleton the camera sets down, and where a thing stands inside a billboard or a
    /// held thing, which the camera's turn of what holds it carries.
    func asksCamera(_ what: String, _ name: String, _ y: Target) -> String? {
        if what == "joint_seen" { return "reads `\(name)` as the camera sees it" }
        guard Bingo.jointReaders.contains(what) else { return nil }
        if case .group(let g) = y, let (u, _) = jointOf(g) {
            return skeletonAsksCamera(u) ? "reads a joint of `\(label(.group(u)))`, which turns with the camera" : nil
        }
        if what == "world", let p = actor(y).parent, facesCamera(.group(p)) {
            return "reads where `\(label(y))` stands, which the camera's turn of what holds it carries"
        }
        return nil
    }

    /// Each thing whose pose or outline is worked out from the camera's values, with why: one whose formulas, or whose
    /// use's reaches and looks, make a read that asks for the camera, and a cast shade whose caster stands on another
    /// plane, carried there through the camera.
    func cameraAskers() throws -> [Target: String] {
        var out: [Target: String] = [:]
        let things = groups.indices.map { Target.group($0) } + actors.indices.map { Target.shape($0) }
        for x in things {
            guard framed(x) else { continue }
            for kept in Scene.frameOrder(actor(x).frame).flatMap(\.chain) {
                for r in kept.reads() {
                    for y in try reached(r, for: kept) {
                        if out[x] == nil, let why = asksCamera(r.what, r.name, y) { out[x] = why }
                    }
                }
            }
        }
        for u in useRigs.keys.sorted() {
            for (_, kept) in useRigs[u]!.formulas {
                for r in kept.reads() {
                    for y in try reached(r, for: kept) {
                        if out[.group(u)] == nil, let why = asksCamera(r.what, r.name, y) { out[.group(u)] = why }
                    }
                }
            }
        }
        for (n, a) in actors.enumerated() {
            guard let path = a.shape as? PathShape, path.reach != nil, a.operands.count > 1 else { continue }
            if plane(of: .shape(a.operands[0])) != plane(of: .shape(a.operands[1])) {
                out[.shape(n)] = "is a cast shade from `\(label(.shape(a.operands[0])))` on another plane, carried onto its own through the camera"
            }
        }
        return out
    }

    /// Refuses, when the movie is read, a camera whose formula reads a thing whose place needs the camera: a read
    /// that asks for the camera itself, and a thing it reads that is worked out, through any number of others, from a
    /// thing that asks for it. Each refusal names the chain. Keeps what each camera reads, for its stirs.
    func checkCameraReads() throws {
        let cameras = readingCameras
        guard !cameras.isEmpty else { return }
        let askers = try cameraAskers()
        for (key, track) in cameras {
            var targets: [Target] = []
            for name in track.frame.keys.sorted() {
                let kept = track.frame[name]!
                for r in kept.reads() {
                    for y in try reached(r, for: kept) {
                        targets.append(y)
                        if let why = asksCamera(r.what, r.name, y) {
                            throw LivenError("`\(kept.path)` is `\(kept.text)`: the camera \(why): a camera cannot follow where it puts a thing")
                        }
                        // A walk from what it reads, through what each is worked out from, to a thing that asks for the
                        // camera, with the step it came by.
                        var came: [Target: (from: Target, how: String)] = [:]
                        var queue = [y], seen: Set<Target> = [y]
                        var found: Target?
                        while found == nil, !queue.isEmpty {
                            let u = queue.removeFirst()
                            if askers[u] != nil { found = u; break }
                            for (v, how) in dependencies(u, reads: frameReadEdges) where !seen.contains(v) {
                                seen.insert(v)
                                came[v] = (u, how)
                                queue.append(v)
                            }
                        }
                        guard let end = found else { continue }
                        var steps: [(how: String, to: Target)] = []
                        var at = end
                        while at != y, let back = came[at] {
                            steps.insert((back.how, at), at: 0)
                            at = back.from
                        }
                        var text = "the camera reads `\(label(y))`"
                        for s in steps { text += ", which \(s.how) `\(label(s.to))`" }
                        text += ", which \(askers[end]!)"
                        throw LivenError("`\(kept.path)` is `\(kept.text)`: \(text): a camera cannot follow a thing whose place needs the camera")
                    }
                }
            }
            cameraReadTargets[key] = targets
        }
    }

    /// The stirs of what each camera reads, by its key: where each thing it reads, or a group above that thing, stirs;
    /// nil where one of them stirs the whole movie. Worked out before the things' own stirs, which a form's read.
    func workCameraReadStirs() -> [Int: [ClosedRange<Double>]?] {
        var out: [Int: [ClosedRange<Double>]?] = [:]
        for (key, targets) in cameraReadTargets {
            var eased: [ClosedRange<Double>]? = []
            var seen = Set<Target>()
            walk: for y in targets where seen.insert(y).inserted {
                var up: Target? = y, steps = 0
                while let x = up, steps <= groups.count {
                    guard let s = stirs(of: actor(x)) else { eased = nil; break walk }
                    eased! += s
                    up = actor(x).parent.map(Target.group)
                    steps += 1
                }
            }
            out[key] = .some(eased)
        }
        return out
    }

    /// Each camera's formulas that read the scene worked out strictly at every frame of its stretch up to `through`
    /// that they have not been yet, each frame a pass of its own, after the things' own sweep: a formula that fails,
    /// gives the wrong kind, or brings the camera to where it looks is refused with its moment named.
    func sweepCameras(through: Double) throws {
        let cameras = readingCameras
        let fps = env.fps
        let count = Simulation.whole((min(through, until) * fps).rounded(.up)) + 1
        guard !cameras.isEmpty, count > cameraSwept else { return }
        defer { cameraSwept = count }
        let first = cameraSwept, keeps = keepsFrames
        try MomentMemo.during(hasMoments) {
            for k in first..<count {
                let t = Double(k) / fps
                let key = env.shots.map { $0.shot(at: t) } ?? Scene.movieCamera
                guard let track = cameras.first(where: { $0.key == key })?.track else { continue }
                try PoseMemo.fresh {
                    try FrameLetMemo.during(keeps) {
                        do {
                            _ = try workingOn {
                                try track.values(at: t - track.start, width: env.width, height: env.height, strict: true, reading: cameraReading(at: t))
                            }
                        } catch let e as LivenError {
                            throw LivenError("\(e.description) at t = \(String(format: "%.2f", t)) s (frame \(k))")
                        }
                    }
                }
            }
        }
    }
}
