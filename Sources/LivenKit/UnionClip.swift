import CoreGraphics

/// A union read only as a clip. What a clip needs of an `op = "union"` path is where any of its operands covers,
/// each filled by its own rule, and that needs no boolean operation; only something that reads the path as an
/// outline needs the operands combined. So a union that is drawn nowhere and that nothing reads as an outline is
/// marked when the movie is read (`clipOnlyUnions`): `posed` stands it at the union of its operands' boxes, which is
/// the box of their union, and builds nothing, and a clip asks it for its operands as they stand (`clipParts`). Its
/// combined outline is still made, once a pass, for what asks for it anyway (`frameOutline`).
extension Scene {
    /// The `op = "union"` paths read only as a `clip`, by index into `actors`. A path is left out that is drawn
    /// (neither hidden nor without fill, stroke, edge and core), echoed, rounded by a `radius`, a cast shade
    /// (`reach`), simulated or under physics, or whose outline anything reads: a `trace`, a further `op`, a
    /// `floor`, a move `along` it, or a `frame` or `step` formula's `along`, `heading` or `length`.
    func clipOnlyUnions() throws -> Set<Int> {
        let candidates = actors.indices.filter { n in
            // The shape asked first, so a thing that is no union is never copied whole.
            guard let path = actors[n].shape as? PathShape, path.op == .union, path.radius == 0, path.reach == nil else { return false }
            let a = actors[n]
            guard a.echo == nil, a.simulation == nil, a.physics == nil else { return false }
            let paint = path.paint
            return hidden(a) || (paint.fill == nil && paint.stroke == nil && !paint.edge && paint.core == nil)
        }
        guard !candidates.isEmpty else { return [] }
        func readOutlines(_ kept: Bingo.Kept, _ read: inout Set<Int>) throws {
            for r in kept.reads() where Bingo.outlineReaders.contains(r.what) {
                for case .shape(let n) in try reached(r, for: kept) { read.insert(n) }
            }
        }
        // Each thing read through its array, so the many that read no outline are never copied whole; the
        // formulas are taken in the order they were gathered in, so a refusal is the one it was.
        func scan(_ things: [Actor], _ n: Int, _ read: inout Set<Int>, _ usesRead: inout Set<Int>) throws {
            if let trace = things[n].trace { read.insert(trace.shape) }
            if !things[n].operands.isEmpty { read.formUnion(things[n].operands) }
            if let floor = things[n].floor { read.insert(floor) }
            if !things[n].moves.isEmpty {
                for m in things[n].moves {
                    if case .shape(let n, _, _, _)? = m.along { read.insert(n) }
                }
            }
            let frame = things[n].frame
            if !frame.isEmpty {
                for (_, chain) in Scene.frameOrder(frame) {
                    for kept in chain { try readOutlines(kept, &read) }
                }
            }
            // A use's params are read once a piece, by the first of its things there; a refusal in them is met first
            // at the use's first thing, as it was.
            if let use = things[n].paramUse, usesRead.insert(use).inserted, let tracks = paramTracks[use] {
                for track in tracks.values { if let kept = track.formula { try readOutlines(kept, &read) } }
            }
            if let step = things[n].physics?.step {
                for kept in step.values { try readOutlines(kept, &read) }
            }
        }
        // The shapes and then the groups, worked across the cores in pieces, each stopping at its first refusal; the
        // pieces are gathered in order, so the refusal thrown is the first one thread would meet.
        let count = actors.count + groups.count
        let workers = Cores.workers
        let split = workers > 1 && (count >= Scene.buildFloor || Cores.ignoresFloors) ? workers : 1
        let pieces = split > 1 ? min(count, split * 4) : 1
        let done = Cores.each(pieces, workers: split) { c -> (read: Set<Int>, refused: Error?) in
            var read = Set<Int>(), usesRead = Set<Int>()
            for k in (c * count / pieces) ..< ((c + 1) * count / pieces) {
                do {
                    if k < actors.count { try scan(actors, k, &read, &usesRead) } else { try scan(groups, k - actors.count, &read, &usesRead) }
                } catch {
                    return (read, error)
                }
            }
            return (read, nil)
        }
        var read = Set<Int>()
        for piece in done {
            read.formUnion(piece.read)
            if let refused = piece.refused { throw refused }
        }
        return Set(candidates).subtracting(read)
    }

    /// What clip `n` covers at `t`: each operand's outline as it stands, with the rule it is filled by and its
    /// index, for a union read only as a clip; else `n`'s own outline. A clip covers where any part does. Nil while
    /// `n` is not in the frame. `wobbled` bends each part by the hand `n` is drawn by, as `frameOutline` bends `n`'s
    /// own outline. Kept for the pass in its `PoseMemo`, however many shapes the clip is asked for by.
    func clipParts(_ n: Int, _ t: Double, wobbled: Bool = false, memo: WobbleMemo? = nil) -> [(path: CGPath, rule: CGPathFillRule, shape: Int)]? {
        guard clipOnly.contains(n) else {
            return frameOutline(n, t, wobbled: wobbled, memo: memo).map { [($0.path, $0.rule, n)] }
        }
        let key = PoseMemo.PartsKey(scene: ObjectIdentifier(self), shape: n, t: t.bitPattern, wobbled: wobbled)
        if let known = PoseMemo.current?.parts[key] { return known }
        var parts: [(path: CGPath, rule: CGPathFillRule, shape: Int)]?
        if let (p, _) = framePose(actors[n], t) {
            let hand = wobbled ? wobble(n, at: t, memo: memo) : nil
            // The hand bends the combined outline about the union's own center, before it is placed (`frameOutline`),
            // so each part is bent in that same space and the field lies on the parts where it lay on the outline.
            let place = p.isPlain ? CGAffineTransform(translationX: p.x, y: p.y).rotated(by: p.tilt * .pi / 180) : p.frameMatrix(group: false)
            func bent(_ path: CGPath) -> CGPath {
                guard let hand, hand.amplitude > 0 else { return path }
                var into = place.inverted(), back = place
                guard let local = path.copy(using: &into), let out = hand.displace(local).copy(using: &back) else { return path }
                return out
            }
            parts = actors[n].operands.compactMap { o in
                guard let (path, rule) = frameOutline(o, t) else { return nil }
                return (bent(path), rule, o)
            }
        }
        PoseMemo.current?.parts[key] = .some(parts)
        return parts
    }

    /// The outline a path built by `op` is posed with no copy of: a union read only as a clip, combined from its
    /// operands as they stand at `t`, about the center of the box `p` gives it, for what reads its outline all the
    /// same (the canvas, the box a sheet is fitted to). Kept for the pass in its `PoseMemo`.
    func clipOnlyOutline(_ n: Int, _ p: Pose, _ t: Double) -> CGPath {
        let key = PoseMemo.MeasureKey(scene: ObjectIdentifier(self), shape: n, t: t.bitPattern)
        if let known = PoseMemo.current?.unions[key] { return known }
        let outlines = actors[n].operands.map { frameOutline($0, t) ?? (CGMutablePath(), .winding) }
        var center = CGAffineTransform(translationX: -p.x, y: -p.y)
        let path = PathShape.combine(.union, outlines).copy(using: &center) ?? CGMutablePath()
        PoseMemo.current?.unions[key] = path
        return path
    }
}
