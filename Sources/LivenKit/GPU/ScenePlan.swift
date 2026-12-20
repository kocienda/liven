import AppKit
import IOSurface
import LivenEngine

/// A scene's pictures as plans: the walk that says what each frame paints and in what order, which the GPU painter
/// paints.
///
/// The ground, a card, a scrim, a light edge, a cell's light and every shape are planned as paint operations, a
/// shape's with the style's shadow where it casts it and the way they reach the picture: as they are, or
/// flattened first (`FramePlan.way`). What clips one is carried with it as masks, and a split shot's half as a
/// scissor.
extension Scene {
    /// The frame at `t` painted onto a surface by the GPU painter, as the movie has it.
    public func surface(at t: Double) throws -> IOSurface? { try surface(at: t, moved: [:]) }

    /// The frame at `t` painted onto a surface by the GPU painter. Each thing `moved`
    /// names by its address in the file stands where the affine, in the frame's space, takes it from where the
    /// movie puts it, with everything in it: what the Stage shows of a gesture before its edit is read. What is
    /// kept of the drawing stays kept, and only where it is set down changes. A thing placed `on` a moved one
    /// stays where the movie has it: an anchor is resolved when the movie is read.
    public func surface(at t: Double, moved: [SceneFile.Address: CGAffineTransform]) throws -> IOSurface? {
        try MetalPainter.surface(store: paintStore) { try plan(at: t, scale: 1, ground: true, store: paintStore, moved: moved) }
    }

    /// The same frame as an image.
    public func image(at t: Double, moved: [SceneFile.Address: CGAffineTransform]) throws -> CGImage {
        try MetalPainter.picture(store: paintStore) { try plan(at: t, scale: 1, ground: true, store: paintStore, moved: moved) }
    }

    /// The frame at `t` painted in depth, for `liven timing --deep`: through a perspective camera that sees the
    /// frame face on and fills the picture with it, each top-level thing a plane of its own, so a reading pays what
    /// a deep picture pays, the second drawing into depth, its changes of pipeline and the strokes widened on the
    /// picture. It is a reading's picture and no movie's: no key of a movie asks for it.
    package func deepImage(at t: Double) throws -> CGImage {
        try MetalPainter.picture(store: paintStore) { try plan(at: t, scale: 1, ground: true, store: paintStore, deep: true) }
    }

    /// The camera `deepImage` sees by: 30° of field, as far back from the frame's middle as shows its height whole.
    static func faceOn(width: Double, height: Double) -> Camera {
        let field = Double.pi / 6, back = height / 2 / tan(field / 2)
        return Camera(eye: Point3(width / 2, height / 2, back), target: Point3(width / 2, height / 2, 0),
                      lens: .perspective(fieldOfView: field), near: back / 10, far: back * 10)
    }

    /// Each item's plane in a deep reading: the top-level thing it is of, a shape that stands alone or the outermost
    /// group above it, so a thing's shapes, edges, echoes, lights, contact shadows and lamps are one plane in their
    /// order. The ground and what stands in its place are each a plane alone.
    private func topLevelPlanes(_ plan: inout FramePlan) {
        let facts = paintFacts
        func plane(of n: Int) -> Int? {
            guard n >= 0, n < facts.shapeParent.count else { return nil }
            var top = -1, i = facts.shapeParent[n]
            while i >= 0 { top = i; i = facts.groupParent[i] }
            return top >= 0 ? -(top + 1) : n
        }
        for k in plan.items.indices {
            switch plan.items[k].source {
            case .shape(let n), .edge(let n), .echo(let n, _), .light(let n), .glow(let n), .contact(let n, _), .lamp(let n, _):
                plan.items[k].plane = plane(of: n)
            case .ground, .card, .window, .pile, .tray:
                break
            }
        }
    }

    /// A plan's items as they stand under the movie's camera. Every item of a shape, its edge, echo, light, contact
    /// shadow and lamp among them, says its plane, the picture plane, so they keep their listed order among
    /// themselves. The picture's own items are set down square to the camera (`facing`): the ground, with a card or
    /// a scrim among its marks, just inside the far limit, and a pip's window just inside the near one, so the
    /// clipper cuts neither and the frame's rect fills the picture whatever the camera. And every line is cut in
    /// its plane, so it grows and shrinks with its thing, and is kept as a flat picture's is; but a held thing's,
    /// which is widened on the picture as the thing is held at its size.
    private func stand(_ plan: inout FramePlan, under camera: Camera) {
        let held = standings.held
        let W = env.width, H = env.height
        let intoPlan = Transform3.frame(height: H).inverse ?? .identity
        let far = intoPlan * Self.facing(camera, at: camera.far * (1 - 1e-6), width: W, height: H)
        let near = intoPlan * Self.facing(camera, at: camera.near * (1 + 1e-6), width: W, height: H)
        for k in plan.items.indices {
            switch plan.items[k].source {
            case .shape(let n) where formPlaces[n] != nil:
                // A form kept by the store keeps the sheet it was set down on: its own, and a mark its form's.
                if plan.items[k].plane == nil { plan.items[k].plane = formPlane(n) }
            case .shape, .edge, .echo, .light, .glow, .contact, .lamp:
                if plan.items[k].plane == nil { plan.items[k].plane = Self.picturePlane }
            case .ground, .card:
                plan.items[k].place = far * plan.items[k].place
            case .window:
                plan.items[k].place = near * plan.items[k].place
            case .pile, .tray:
                break
            }
            switch plan.items[k].source {
            case .shape(let n), .edge(let n), .echo(let n, _), .glow(let n):
                if n < held.count, held[n] { continue }
                // A form's lines are on the picture already, at the width it is seen at.
                if formPlaces[n] != nil { continue }
            default: break
            }
            for j in plan.items[k].ops.indices {
                if case .stroke(let path, var style, let ink, let box, let lineSpace) = plan.items[k].ops[j], !style.narrows {
                    style.narrows = true
                    plan.items[k].ops[j] = .stroke(path, style, ink: ink, box: box, lineSpace: lineSpace)
                }
            }
        }
    }

    /// The affine each shape takes from the things `moved` names: its own and every group's above it, the
    /// innermost first. Nil where nothing is moved.
    private func movedShapes(_ moved: [SceneFile.Address: CGAffineTransform]) -> [CGAffineTransform?]? {
        if moved.isEmpty { return nil }
        let facts = paintFacts
        var out = [CGAffineTransform?](repeating: nil, count: actors.count)
        var ofGroup = [CGAffineTransform?](repeating: nil, count: groups.count)
        var any = false, anyGroup = false
        for (address, m) in moved {
            for n in facts.shapesAt[address] ?? [] { out[n] = m; any = true }
            for i in facts.groupsAt[address] ?? [] { ofGroup[i] = m; anyGroup = true }
        }
        if anyGroup {
            for n in out.indices {
                var i = facts.shapeParent[n]
                while i >= 0 {
                    if let g = ofGroup[i] {
                        out[n] = out[n]?.concatenating(g) ?? g
                        any = true
                    }
                    i = facts.groupParent[i]
                }
            }
        }
        return any ? out : nil
    }

    /// The frame at `t`, `scale` times its size, as `image(at:scale:ground:)` draws it. With `store`, a shape
    /// the store already holds is planned as stored: it is not posed and its kind is not asked for its marks.
    /// Asked from a thread with a small stack, a dispatch worker's half a megabyte, it is planned on a stack of
    /// `Cores.stackSize` (`Cores.deep`), since a picture reads its things' poses through formulas and other
    /// things as deep as a load does; a thread with half that or more, the main thread among them, plans it here.
    func plan(at t: Double, scale: Double, ground: Bool, store: PaintStore? = nil, moved: [SceneFile.Address: CGAffineTransform] = [:], deep: Bool = false) throws -> FramePlan {
        try Cores.deep(atLeast: Cores.stackSize / 2) { try planned(at: t, scale: scale, ground: ground, store: store, moved: moved, deep: deep) }
    }

    private func planned(at t: Double, scale: Double, ground: Bool, store: PaintStore?, moved: [SceneFile.Address: CGAffineTransform], deep: Bool) throws -> FramePlan {
        let px = scale == 1 ? (width: Int(env.width), height: Int(env.height)) : try pixels(scale: scale)
        var plan = FramePlan(width: env.width, height: env.height, pixels: px)
        // What `makeCanvas` scales a picture by; a picture at the frame's own size is not scaled.
        if scale != 1 { plan.toPixels = CGAffineTransform(scaleX: Double(px.width) / env.width, y: Double(px.height) / env.height) }
        plan.camera = deep ? Self.faceOn(width: env.width, height: env.height) : camera(at: t)
        // A camera with an aperture keeps the picture's depth and blurs it by its focus.
        if !deep, plan.camera != nil { plan.focus = focus(at: t) }
        if let store { plan.view = store.view(PaintStore.Config(plan), things: actors.count) }
        let there = groundAlpha(t)
        addGround(to: &plan, t, ground: ground, alpha: there)
        try addShapes(to: &plan, t, ground: there, shadowScale: 1, scale: scale, outer: .identity, keeps: true, moved: movedShapes(moved), world: !deep && plan.camera != nil && standings.any, store: store)
        addWindow(to: &plan, t)
        if deep { topLevelPlanes(&plan) } else if let camera = plan.camera { stand(&plan, under: camera) }
        return plan
    }

    /// A poster of panels, as `image(at:panels:)` draws it: the ground once at `t`, then each panel's shapes as
    /// they stand at the panel's own time, under the panel's transform, none clipped to its panel.
    func plan(at t: Double, panels: [Panel]) throws -> FramePlan {
        try Cores.deep(atLeast: Cores.stackSize / 2) { try planned(at: t, panels: panels) }
    }

    private func planned(at t: Double, panels: [Panel]) throws -> FramePlan {
        let px = (width: Int(env.width), height: Int(env.height))
        if statesCamera { throw LivenError("a poster of panels is flat: a movie with a `[camera]` shows one frame as its poster") }
        var plan = FramePlan(width: env.width, height: env.height, pixels: px)
        addGround(to: &plan, t, ground: true, alpha: 1)
        for panel in panels {
            let outer = CGAffineTransform(translationX: env.width / 2, y: panel.to)
                .scaledBy(x: panel.scale, y: panel.scale)
                .translatedBy(x: -env.width / 2, y: -panel.from)
            try addShapes(to: &plan, panel.t, ground: 1, shadowScale: panel.scale, scale: 1, outer: outer, keeps: false)
        }
        return plan
    }

    /// The ground under the frame at `t`, as one item about the frame's middle. A scene with no shots has the one
    /// ground, drawn when `ground` is on. In a movie with shots it is the shot's: nothing for a camera or a footage
    /// shot, the style's ground over the frame for a graphic or a pip and over its half for a split, both only when
    /// `ground` is on, and an overlay's scrim over the frame whether or not it is, since the scrim is the shot's
    /// content. With the cards on, the camera's place, the whole frame for a camera shot or an overlay and the other
    /// half for a split, holds the shot's card, under an overlay's scrim; a footage shot's card fills the frame, and a
    /// pip's window is drawn over its things. None where nothing would be drawn whatever the moment.
    private func addGround(to plan: inout FramePlan, _ t: Double, ground: Bool, alpha: Double) {
        if env.shots == nil, !ground { return }
        let W = env.width, H = env.height
        var item = FramePlan.Item(source: .ground, place: Transform3(CGAffineTransform(translationX: W / 2, y: H / 2)), route: .direct)
        // A card is written in the frame and moved to stand about its middle, as the ground's marks do.
        let middle = CGAffineTransform(translationX: -W / 2, y: -H / 2)
        let frame = CGRect(x: 0, y: 0, width: W, height: H)
        let whole = CGPath(rect: CGRect(x: -W / 2, y: -H / 2, width: W, height: H), transform: nil)
        if let shots = env.shots {
            let shot = shots.shots[shots.shot(at: t)]
            switch shot.kind {
            case .camera, .footage:
                if env.cards { item.ops = cardOps(shot, in: frame, about: middle) }
            case .graphic, .pip:
                if ground { item.ops = groundOps(alpha: alpha) }
            case .split:
                guard let half = splitHalf(shot), let camera = Shots.cameraHalf(of: shot, width: W, height: H) else { break }
                if env.cards {
                    // The ground inside its half, as a clip cuts it, then the card on the other.
                    let marks = ground ? groundOps(alpha: alpha) : []
                    if !marks.isEmpty { item.ops = [.beginClip(CGPath(rect: half.applying(middle), transform: nil), rule: .winding)] + marks + [.endClip] }
                    item.ops += cardOps(shot, in: camera, about: middle)
                } else if ground {
                    item.ops = groundOps(alpha: alpha)
                    item.scissor = half.applying(plan.toPixels)
                }
            case .overlay:
                if env.cards { item.ops = cardOps(shot, in: frame, about: middle) }
                if let scrim = shot.scrim, scrim.opacity > 0 {
                    item.ops.append(.fill(whole, rule: .winding, ink: .color(rgb(scrim.color, scrim.opacity)), box: CGSize(width: W, height: H)))
                }
            }
        } else {
            item.ops = groundOps(alpha: alpha)
        }
        plan.items.append(item)
    }

    /// A shot's card over the whole frame, its note in its first words' place, on a clear picture: what the
    /// animatic shows for a drawn shot that holds nothing yet. One item of `cardOps`, painted by the GPU painter.
    func cardImage(_ shot: Shots.Shot) throws -> CGImage {
        let W = env.width, H = env.height
        return try MetalPainter.picture(store: paintStore) {
            var plan = FramePlan(width: W, height: H, pixels: (width: Int(W), height: Int(H)))
            // Written in the frame and moved to stand about its middle, as the ground's card is.
            var item = FramePlan.Item(source: .ground, place: Transform3(CGAffineTransform(translationX: W / 2, y: H / 2)), route: .direct)
            item.ops = cardOps(shot, in: CGRect(x: 0, y: 0, width: W, height: H), note: true, about: CGAffineTransform(translationX: -W / 2, y: -H / 2))
            plan.items.append(item)
            return plan
        }
    }

    /// A shot's card in `rect` (`card`), written in the frame and moved by `about`: inside the rect, or a pip's
    /// window's `outline`, its ground, its rule inset from the rect's edge or along the outline's own, and each line
    /// of type as its glyphs' outlines, set where `laidLines` sets it.
    func cardOps(_ shot: Shots.Shot, in rect: CGRect, note: Bool = false, outline: CGPath? = nil, about: CGAffineTransform) -> [PaintOp] {
        let card = card(shot, in: rect, note: note)
        var about = about
        func moved(_ path: CGPath) -> CGPath { path.copy(using: &about) ?? path }
        let box = rect.size
        let rule = Fill.color(rgb(card.ink, 0.4))
        var ops: [PaintOp] = [
            .beginClip(moved(outline ?? CGPath(rect: rect, transform: nil)), rule: .winding),
            .fill(moved(CGPath(rect: rect, transform: nil)), rule: .winding, ink: .color(rgb(card.fill)), box: box),
        ]
        if let outline {
            // Half the rule's width falls inside the clip: a 3 px edge, as the full card's rule is.
            ops.append(.stroke(moved(outline), StrokeStyle(width: 6), ink: rule, box: box, lineSpace: nil))
        } else {
            let inset = rect.insetBy(dx: 24, dy: 24)
            if !inset.isNull, !inset.isEmpty { ops.append(.stroke(moved(CGPath(rect: inset, transform: nil)), StrokeStyle(width: 3), ink: rule, box: box, lineSpace: nil)) }
        }
        for set in laidLines(card.lines, ink: card.ink, centeredIn: rect, room: card.room, gap: card.gap) {
            let glyphs = lineGlyphs(set.line, font: set.font, x0: set.x, y0: set.baseline, scale: set.fit).map {
                PlacedGlyph(font: $0.font, glyph: $0.glyph, place: $0.place.concatenating(about))
            }
            let letters = glyphOutline(glyphs)
            if !letters.isEmpty { ops.append(.fill(letters, rule: .winding, ink: .color(rgb(card.ink)), box: box)) }
            ops += colorGlyphOps(glyphs)
        }
        ops.append(.endClip)
        return ops
    }

    /// The style's ground at `alpha`, its color and pattern over the whole frame, about the frame's middle: the frame filled in the
    /// ground's color, or from it at the top to its `to` at the bottom, then its grid as one stroke over all its
    /// lines or its dots as one fill over all its discs. Nothing where the style has no ground.
    private func groundOps(alpha: Double) -> [PaintOp] {
        let g = env.style.ground
        if alpha <= 0 || g.pattern == "none" { return [] }
        let W = env.width, H = env.height
        let box = CGSize(width: W, height: H)
        // Paths are written in the frame and moved to stand about its middle, where a gradient's box is.
        let middle = CGAffineTransform(translationX: -W / 2, y: -H / 2)
        let whole = CGPath(rect: CGRect(x: -W / 2, y: -H / 2, width: W, height: H), transform: nil)
        var ops: [PaintOp] = []
        let space = CGColorSpace(name: CGColorSpace.sRGB)!
        if let to = g.to, let colors = CGGradient(colorsSpace: space, colors: [rgb(g.color, alpha), rgb(to, alpha)] as CFArray, locations: [0, 1]) {
            let gradient = Gradient(stops: [Gradient.Stop(at: 0, color: g.color), Gradient.Stop(at: 1, color: to)], angle: 90)
            ops.append(.fill(whole, rule: .winding, ink: .gradient(gradient, colors), box: box))
        } else if g.to == nil {
            ops.append(.fill(whole, rule: .winding, ink: .color(rgb(g.color, alpha)), box: box))
        }
        let ink = Fill.color(rgb(g.line, alpha * g.lineAlpha))
        guard g.pitch > 0 else { return ops }
        switch g.pattern {
        case "grid":
            let lines = CGMutablePath()
            var x = g.pitch / 2
            while x < W { lines.move(to: CGPoint(x: x, y: 0), transform: middle); lines.addLine(to: CGPoint(x: x, y: H), transform: middle); x += g.pitch }
            var y = g.pitch / 2
            while y < H { lines.move(to: CGPoint(x: 0, y: y), transform: middle); lines.addLine(to: CGPoint(x: W, y: y), transform: middle); y += g.pitch }
            ops.append(.stroke(lines, StrokeStyle(width: g.lineWidth), ink: ink, box: box, lineSpace: nil))
        case "dots":
            let discs = CGMutablePath()
            let r = max(g.lineWidth, 1) * 1.5
            var y = g.pitch / 2
            while y < H {
                var x = g.pitch / 2
                while x < W { discs.addEllipse(in: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r), transform: middle); x += g.pitch }
                y += g.pitch
            }
            ops.append(.fill(discs, rule: .winding, ink: ink, box: box))
        default:
            break
        }
        return ops
    }

    /// A pip's window over its things, with the cards on.
    private func addWindow(to plan: inout FramePlan, _ t: Double) {
        guard env.cards, let shots = env.shots else { return }
        let shot = shots.shots[shots.shot(at: t)]
        guard let box = Shots.window(of: shot, width: env.width, height: env.height),
              let path = Shots.windowPath(of: shot, width: env.width, height: env.height) else { return }
        plan.items.append(FramePlan.Item(source: .window, ops: cardOps(shot, in: box, outline: path, about: .identity), route: .direct))
    }

    /// What a plan reads of every shape, none of which changes once the movie is read: worked out once and held
    /// by the scene's store. A shape's item may be kept from the moment it has stopped in the frame, and every
    /// shape whose outline or line it is drawn inside has: after that `RestPoses` holds its pose, its outline and
    /// its lines' widths still. Never a kind that moves while it stands, and nothing where no rest poses are held.
    var paintFacts: PaintStore.Facts {
        paintStore.facts {
            var facts = PaintStore.Facts(hidden: [], plain: [], from: [], top: [], tops: [])
            facts.top = actors.map { a in
                var top = -1, up = a.parent
                while let i = up {
                    top = i
                    up = groups[i].parent
                }
                return top
            }
            facts.tops = Array(Set(facts.top.filter { $0 >= 0 })).sorted()
            facts.hidden = actors.map { hidden($0) }
            for (n, a) in actors.enumerated() { if let address = a.address { facts.shapesAt[address, default: []].append(n) } }
            for (i, g) in groups.enumerated() { if let address = g.address { facts.groupsAt[address, default: []].append(i) } }
            facts.shapeParent = actors.map { $0.parent ?? -1 }
            facts.groupParent = groups.map { $0.parent ?? -1 }
            facts.plain = actors.indices.map { echoStarts[$0] == nil && actors[$0].echo == nil && edgeStarts[$0] == nil && contactStarts[$0] == nil && actors[$0].lamp == nil && !(actors[$0].tuck?.light ?? false) }
            facts.from = actors.indices.map { n in
                let a = actors[n]
                guard let rest = restPoses, let shape = a.shape, !shape.moves else { return .infinity }
                var settle = rest.shapeFrame[n]
                // A host a `frame.rise` moves, and art over it, is made anew in each frame till its reliefs stop.
                settle = max(settle, riseSettle(of: n))
                if let host = formPlaces[n]?.over { settle = max(settle, riseSettle(of: host)) }
                if let c = a.clip { settle = max(settle, rest.shapeFrame[c]) }
                if let l = a.trace { settle = max(settle, rest.shapeFrame[l.0]) }
                var up = a.parent
                while let i = up {
                    if let c = groups[i].clip { settle = max(settle, rest.shapeFrame[c]) }
                    if let l = groups[i].trace { settle = max(settle, rest.shapeFrame[l.0]) }
                    up = groups[i].parent
                }
                return settle < until ? settle : .infinity
            }
            return facts
        }
    }

    /// The shapes as they stand at `t`, with their echoes, light edges and cells' lights, in `paint`'s order.
    /// `outer` is a panel's transform, the identity for a whole frame. With `keeps`, an item of a shape that has
    /// stopped says so (`FramePlan.Keep`), and one the plan's view of the store holds is planned as stored.
    ///
    /// A movie of many shapes is planned in chunks of its shapes across `Cores.workers`, each chunk as a paint
    /// runs it, and the chunks' items joined in order: the plan one worker makes. The shapes are walked in the
    /// order the frame draws them in (`drawOrder(at:)`), which is the array's unless a `frame.z` says otherwise.
    ///
    /// `moved` is the affine each shape under a thing the Stage is moving takes, in the frame's space: its marks,
    /// its echoes and its light edge take it after their own transform, and so does its outline wherever it is
    /// a mask. Such an item is not kept as it stands, and one already kept is set down moved.
    ///
    /// With `world`, the plan is seen by the movie's camera and something stands off the picture plane: each
    /// item of a thing with a standing is set down by it, its flat place taken into the world and back into the
    /// frame's coordinates, and says the plane it lies on; its clips are laid on that plane with it. An item of a
    /// thing with none is left as it is flat, on the picture plane.
    private func addShapes(to plan: inout FramePlan, _ t: Double, ground: Double, shadowScale: Double, scale: Double, outer: CGAffineTransform, keeps: Bool, moved: [CGAffineTransform?]? = nil, world: Bool = false, store: PaintStore? = nil) throws {
        let camera = plan.camera
        let toWorld = Transform3.frame(height: env.height), fromWorld = toWorld.inverse ?? .identity
        /// Shape `n`'s standing at `then`, as a transform of the frame's coordinates, and its plane.
        func stood(_ n: Int, at then: Double) -> (space: Transform3, plane: Int)? {
            guard world, let s = standing(of: .shape(n), at: then, camera: camera) else { return nil }
            return (fromWorld * s.world * toWorld, s.plane)
        }
        /// Whether shape `n`'s standing turns with the camera, so what the store keeps of it was kept at another
        /// place than it stands at now.
        func facing(_ n: Int) -> Bool { world && n < standings.facing.count && standings.facing[n] }
        let half = env.shots.flatMap { splitHalf($0.shots[$0.shot(at: t)]) }
        let toPixels = outer.concatenating(plan.toPixels)
        let scissor = half.map { $0.applying(toPixels) }
        let facts = paintFacts
        let view = keeps ? plan.view : nil
        // The plan's space to the picture, by which a kept thing's scale step now is worked out under a camera.
        let deep = plan.deep
        let seen = deep ? plan.world : .identity
        /// Whether a kept thing may now be cut at another scale step: never in a flat plan, nor for one not moved
        /// under the world it was cut under, which is nearly every kept thing of nearly every picture. Asked here,
        /// of the kept thing where it lies, so only the few a camera or a gesture has moved are worked out.
        func mayCutAnew(_ world: Transform3?, moved: Transform3?) -> Bool {
            deep && (moved != nil || world?.matrix != seen.matrix)
        }
        let shot = shotOf.isEmpty ? nil : env.shots.map { $0.shot(at: t) }
        // Whether a shape that casts the style's shadow casts one over the ground as it stands at `t`.
        let cast = frameShadow(ground: ground, shadowScale: shadowScale, scale: scale)
        // The outermost groups that are not in the frame, each asked once: nothing in one stands. And the order
        // the frame draws its shapes in: by a `frame.z` where one gives it, else the array's.
        var absent = [Bool](repeating: false, count: groups.count)
        var order: [Int]?
        PoseMemo.during { FrameLetMemo.during(keepsFrames) { MomentMemo.during(hasMoments) {
            for g in facts.tops { absent[g] = framePose(groups[g], t) == nil }
            order = drawOrder(at: t)
        } } }
        // A frame in an order of its own starts each echo and light edge at its first shape drawn in that order,
        // and a shape is plain there by those starts.
        let place = order.map(Scene.places)
        let starts = place.flatMap { echoGroups.isEmpty && edgedShapes.isEmpty && contactOwners.isEmpty ? nil : frameStarts(places: $0) }
        let echoAt = starts?.echo ?? echoStarts, edgeAt = starts?.edge ?? edgeStarts, contactAt = starts?.contact ?? contactStarts
        func isPlain(_ n: Int) -> Bool {
            starts == nil ? facts.plain[n] : echoAt[n] == nil && actors[n].echo == nil && edgeAt[n] == nil && contactAt[n] == nil && actors[n].lamp == nil && !(actors[n].tuck?.light ?? false)
        }
        // Nothing before the last kept shape that hides everything under it is painted, so nothing before it
        // in the frame's order is planned: the painter would leave it out.
        var start = 0
        // In the world a thing listed earlier may stand in front, so the painter settles what is hidden there.
        for n in (world ? [] : view?.covers ?? []) where (place?[n] ?? n) > start && !facts.hidden[n] && t > facts.from[n] {
            if let shot, let k = shotOf[n], k != shot { continue }
            if moved?[n] != nil { continue }
            if let kept = view?.shapes[n], kept.cast == (actors[n].shadow && cast != nil) { start = place?[n] ?? n }
        }

        // Masks as they stand with their shapes moved, and whether any is.
        func shifted(_ clips: [FramePlan.Mask]) -> (clips: [FramePlan.Mask], moved: Bool) {
            // A union read only as a clip moves part by part with its operands.
            guard let moved, clips.contains(where: { $0.parts.contains { moved[$0.shape] != nil } }) else { return (clips, false) }
            return (clips.map { mask in
                var out = mask
                for k in out.parts.indices {
                    guard var m = moved[out.parts[k].shape], let path = out.parts[k].path.copy(using: &m) else { continue }
                    out.parts[k].path = path
                }
                return out
            }, true)
        }

        func items(_ range: Range<Int>) throws -> [FramePlan.Item] {
            var out: [FramePlan.Item] = []
            let memo = env.style.drawing.wobble > 0 ? WobbleMemo() : nil
            // The one sheet the forms of a use that gives a `z` share at a moment: its nearest form's nearness.
            var zSheets: [Int: [Double: Double]] = [:]
            func zSheet(_ n: Int, at then: Double) -> Double? {
                guard let u = formPlaces[n]?.use, formZUses.contains(u) else { return nil }
                if let w = zSheets[u]?[then] { return w }
                let w = formPlaces.compactMap { m, place in place.use == u && place.over == nil && !(actors[m].shape is MeshShape) ? formNear(m, at: then) : nil }.min()
                if let w { zSheets[u, default: [:]][then] = w }
                return w
            }
            func addShape(_ source: FramePlan.Source, _ n: Int, at then: Double, fade: Double, castsShadow: Bool, keep: FramePlan.Keep? = nil) throws {
                let st = stood(n, at: then)
                guard let s = try planned(of: actors[n], at: then, toPixels: toPixels, ground: ground, shadowScale: shadowScale, scale: scale, fade: fade, castsShadow: castsShadow, memo: memo, settingType: st == nil, lens: formLens(camera)) else { return }
                let clips = shifted(s.clips), mine = moved?[n]
                let flat = Transform3(s.transform.concatenating(mine ?? .identity).concatenating(outer))
                var place = st.map { $0.space * flat } ?? flat, plane = st?.plane
                // A form's outline is on the picture already: under a camera it is set down on a sheet square to the
                // camera at its nearness, which fills the picture with the frame, so the depth buffer sets it in front
                // of whatever it stands before. Its sheet is a plane of its own, and a mark lies on its form's.
                if let solid = s.solid {
                    // A mesh stands at its true place in the world, carried into the frame's coordinates, and a gesture
                    // or a panel moves it in the frame's plane as it moves a form's outline.
                    place = Transform3((mine ?? .identity).concatenating(outer)) * fromWorld * solid
                    plane = formPlane(n)
                } else if let near = s.near, let camera {
                    let w = max(zSheet(n, at: then) ?? near, camera.near * (1 + 1e-6))
                    place = fromWorld * Self.facing(camera, at: w, width: env.width, height: env.height) * flat
                    plane = formPlane(n)
                }
                // Its glow first, under it: the same marks flattened, of which only their blurred light is set down.
                // It is planned afresh in every picture and never kept.
                if let glow = s.glow {
                    out.append(FramePlan.Item(source: .glow(n), place: place, ops: s.ops, opacity: s.opacity, shadow: glow, clips: clips.clips, clipMoment: then, clipSpace: st.map { $0.space * Transform3(outer) } ?? Transform3(outer), scissor: scissor, route: .glow,
                                              clipsMoved: clips.moved, plane: plane))
                }
                out.append(FramePlan.Item(source: source, place: place, ops: s.ops, opacity: s.opacity, shadow: s.shadow, clips: clips.clips, clipMoment: then, clipSpace: st.map { $0.space * Transform3(outer) } ?? Transform3(outer), scissor: scissor, route: s.layered ? .layered : .direct,
                                          keep: mine == nil && !clips.moved ? keep.map { FramePlan.Keep(shape: $0.shape, edge: $0.edge, from: $0.from, step: s.step) } : nil, clipsMoved: clips.moved, plane: plane))
            }
            func addEcho(_ echo: Echo, of owner: Actor, _ shapes: [Int]) throws {
                let lt = owner.underClock ? ownTime(owner, t) : t
                for j in stride(from: echo.count, through: 1, by: -1) {
                    let fade = echo.fade ? Double(echo.count + 1 - j) / Double(echo.count + 1) : 1
                    let back = Double(j) * echo.gap
                    let then = owner.underClock ? sceneMoment(owner, local: lt - back, t: t, lt: lt) : t - back
                    for n in shapes { try addShape(.echo(n, j), n, at: then, fade: fade, castsShadow: false) }
                }
            }
            /// A plane's lamp, its steps filled right after the plane.
            func addLamp(_ n: Int) {
                guard actors[n].lamp != nil else { return }
                for (j, step) in lampSteps(n, at: t).enumerated() {
                    let st = stood(n, at: t)
                    out.append(FramePlan.Item(source: .lamp(n, j), place: st.map { $0.space * Transform3(outer) } ?? Transform3(outer), ops: [.fill(step.path, rule: .winding, ink: .color(step.color), box: step.path.boundingBoxOfPath.size)], scissor: scissor, route: .direct, plane: st?.plane))
                }
            }
            try PoseMemo.during { try FrameLetMemo.during(keepsFrames) { try MomentMemo.during(hasMoments) { for spot in range {
                let n = order?[spot] ?? spot
                if facts.hidden[n] { continue }
                if let shot, let k = shotOf[n], k != shot { continue }
                let plain = isPlain(n)
                if plain, facts.top[n] >= 0, absent[facts.top[n]] { continue }
                if !plain {
                    for i in echoAt[n] ?? [] {
                        var shapes = actors.indices.filter { isUnder($0, group: i) && !facts.hidden[$0] }
                        if let place { shapes.sort { place[$0] < place[$1] } }
                        try addEcho(groups[i].echo!, of: groups[i], shapes)
                    }
                    if let echo = actors[n].echo { try addEcho(echo, of: actors[n], [n]) }
                    // Each contact shadow it starts, filled behind all of its thing.
                    for (j, o) in (contactAt[n] ?? []).enumerated() {
                        if let c = contact(o, at: t) {
                            // One laid on a floor on another plane stands on the floor.
                            let st = stood(c.on ?? n, at: t)
                            out.append(FramePlan.Item(source: .contact(n, j), place: st.map { $0.space * Transform3(outer) } ?? Transform3(outer), ops: [.fill(c.path, rule: .winding, ink: .color(c.color), box: c.path.boundingBoxOfPath.size)], scissor: scissor, route: .direct, plane: st?.plane))
                        }
                        // A member in depth's meshes cast themselves: each the mesh it is, slid onto the floor in the
                        // world and painted in one flat color, cut to the floor's outline as a clipped mark is.
                        let cast = meshShadows(o, at: t)
                        if let m = cast {
                            let st = stood(m.floor, at: t), space = st.map { $0.space * Transform3(outer) } ?? Transform3(outer)
                            let clip = FramePlan.Mask(shape: m.floor, path: m.outline, rule: m.rule)
                            for s in m.shadows {
                                var paint = SurfacePaint(color: s.color, toWorld: s.world, band: m.band, bones: s.bones, press: s.press)
                                paint.casts = false
                                paint.morph = s.morph
                                paint.amounts = s.amounts
                                out.append(FramePlan.Item(source: .contact(n, j), place: Transform3(outer) * fromWorld * s.world, ops: [.surface(s.mesh, paint)], clips: [clip], clipMoment: t, clipSpace: space,
                                                          scissor: scissor, route: .direct, plane: st?.plane))
                            }
                        }
                        // Its contact patch after its shadow, so it is what shows where the two overlap: its forms'
                        // as one outline on the floor, and each mesh near the floor set straight down on it, cut to
                        // its lowest share where it is painted. Where the use has meshes that cast, their shadows
                        // stand a little over the floor under a camera, so its forms' patch is set over them as a
                        // mesh's is; a use of forms alone keeps its patch on the floor.
                        if let c = patch(o, at: t) {
                            let st = stood(c.on ?? n, at: t)
                            let lift = deep && cast != nil ? patchLift(o, at: t) : .identity
                            out.append(FramePlan.Item(source: .contact(n, j), place: (st.map { $0.space * Transform3(outer) } ?? Transform3(outer)) * lift, ops: [.fill(c.path, rule: .winding, ink: .color(c.color), box: c.path.boundingBoxOfPath.size)], scissor: scissor, route: .direct, plane: st?.plane))
                        }
                        if let m = meshPatches(o, at: t) {
                            let st = stood(m.floor, at: t), space = st.map { $0.space * Transform3(outer) } ?? Transform3(outer)
                            let clip = FramePlan.Mask(shape: m.floor, path: m.outline, rule: m.rule)
                            for s in m.patches {
                                var paint = SurfacePaint(color: s.color, toWorld: s.world, band: m.band, bones: s.bones, cut: s.cut, press: s.press)
                                paint.casts = false
                                paint.morph = s.morph
                                paint.amounts = s.amounts
                                out.append(FramePlan.Item(source: .contact(n, j), place: Transform3(outer) * fromWorld * s.world, ops: [.surface(s.mesh, paint)], clips: [clip], clipMoment: t, clipSpace: space,
                                                          scissor: scissor, route: .direct, plane: st?.plane))
                            }
                        }
                    }
                    for e in edgeAt[n] ?? [] {
                        // A light edge that turns with the camera is planned afresh in each picture.
                        let stopped = keeps && t > facts.from[e] && !facing(e)
                        // One a camera has brought to another scale step is forgotten and planned afresh, to be
                        // cut at its step now.
                        let edgeMoved = moved?[e].map { Transform3($0) }
                        if stopped, let kept = view?.edges[e], let view, mayCutAnew(kept.world, moved: edgeMoved), plan.cutsAnew(kept, moved: edgeMoved, world: seen) {
                            store?.stale(kept.keep, in: view.set)
                        } else if stopped, let kept = view?.edges[e] {
                            let clips = shifted(kept.clips), st = stood(e, at: t)
                            out.append(FramePlan.Item(source: .edge(e), clips: clips.clips, clipMoment: t, clipSpace: st.map { $0.space * Transform3(outer) } ?? Transform3(outer), scissor: scissor, route: .direct, keep: kept.keep, stored: true, moved: edgeMoved, clipsMoved: clips.moved, plane: st?.plane))
                            continue
                        }
                        // The edge is moved in the frame, under a panel's transform as everything of the frame
                        // is, and drawn inside what its shape is drawn inside.
                        guard let edge = edgeOp(e, at: t, memo: memo), let clips = masks(of: actors[e], at: t, memo: memo) else { continue }
                        let now = shifted(clips), mine = moved?[e]
                        let flat = Transform3(edge.shift.concatenating(mine ?? .identity).concatenating(outer)), st = stood(e, at: t)
                        out.append(FramePlan.Item(source: .edge(e), place: st.map { $0.space * flat } ?? flat, ops: [edge.op], clips: now.clips, clipMoment: t, clipSpace: st.map { $0.space * Transform3(outer) } ?? Transform3(outer), scissor: scissor, route: .direct,
                                                  keep: stopped && mine == nil && !now.moved ? FramePlan.Keep(shape: e, edge: true, from: facts.from[e]) : nil, clipsMoved: now.moved, plane: st?.plane))
                    }
                    if let light = light(actors[n], t) {
                        // A white line 3 px wide about the cell under a white glow, which is the
                        // line's own shadow, with no offset.
                        let lit = Float(0.9 * light.lit)
                        let line = CGPath(roundedRect: light.rect, cornerWidth: 12, cornerHeight: 12, transform: nil)
                        let glow = PaintShadow(dx: 0, dy: 0, blur: Scene.lightBlur * scale, color: SIMD4(lit, lit, lit, lit), light: true)
                        let st = stood(n, at: t)
                        out.append(FramePlan.Item(source: .light(n), place: st.map { $0.space * Transform3(outer) } ?? Transform3(outer), ops: [.stroke(line, StrokeStyle(width: 3), ink: .color(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: light.lit)), box: light.rect.size, lineSpace: nil)],
                                                  shadow: glow, scissor: scissor, route: .layered, plane: st?.plane))
                    }
                }
                // A glowing shape is planned afresh in every picture: its glow is drawn from its marks.
                let stopped = keeps && t > facts.from[n] && actors[n].glow == nil
                if stopped, let kept = view?.shapes[n] {
                    // One made over another ground, with a shadow where there is none now or the other way
                    // round, is not this frame's: the shape is planned afresh and not kept again.
                    let shadow = actors[n].shadow ? cast : nil
                    // A thing that turns with the camera was kept where it stood then: it is set down where it
                    // stands now by the difference, worked from the place the store kept, or planned afresh where
                    // that place has no inverse.
                    var setDown = moved?[n].map { Transform3($0) }
                    let st = stood(n, at: t)
                    var again = false
                    if facing(n), let st, let flat = flatPlace(of: n, at: t) {
                        let now = st.space * Transform3(flat.concatenating(moved?[n] ?? .identity).concatenating(outer))
                        if !Scene.samePlace(now, kept.place) {
                            if let back = kept.place.inverse { setDown = now * back } else { again = true }
                        } else {
                            setDown = nil
                        }
                    }
                    // One a camera has brought to another scale step is forgotten and planned afresh, to be cut
                    // at its step now and kept there, so the picture is the one painted from nothing and the next
                    // one finds it kept.
                    // So is a surface kept at one step of its drawn size that a camera has brought to another.
                    let stepped = formPlaces[n] != nil && kept.keep.step != drawnStep(of: n, at: t, lens: formLens(camera))
                    if !again, let view, stepped || (mayCutAnew(kept.world, moved: setDown) && plan.cutsAnew(kept, moved: setDown, world: seen)) {
                        store?.stale(kept.keep, in: view.set)
                        try addShape(.shape(n), n, at: t, fade: 1, castsShadow: true, keep: FramePlan.Keep(shape: n, from: facts.from[n]))
                        addLamp(n)
                        continue
                    }
                    if kept.cast == (shadow != nil), !again {
                        let clips = shifted(kept.clips)
                        out.append(FramePlan.Item(source: .shape(n), shadow: shadow, clips: clips.clips, clipMoment: t, clipSpace: st.map { $0.space * Transform3(outer) } ?? Transform3(outer), scissor: scissor, route: .direct, keep: kept.keep, stored: true, moved: setDown, clipsMoved: clips.moved, plane: st?.plane))
                    } else {
                        try addShape(.shape(n), n, at: t, fade: 1, castsShadow: true)
                    }
                    addLamp(n)
                    continue
                }
                try addShape(.shape(n), n, at: t, fade: 1, castsShadow: true, keep: stopped ? FramePlan.Keep(shape: n, from: facts.from[n]) : nil)
                addLamp(n)
            } } } }
            return out
        }

        let split = actors.count >= RestPoses.parallelThreshold || Cores.ignoresFloors
        let chunks: [Result<[FramePlan.Item], Error>] = Cores.chunks(actors.count - start, workers: split ? Cores.workers : 1) { range in
            Result { try items(range.lowerBound + start ..< range.upperBound + start) }
        }
        for chunk in chunks { plan.items += try chunk.get() }
    }

    /// The style's shadow as a shape casts it over the ground at `ground`, in the picture's pixels, where Core
    /// Graphics' offset counts up and the picture's counts down; nil where it casts none.
    private func frameShadow(ground: Double, shadowScale: Double, scale: Double) -> PaintShadow? {
        let shadow = env.style.shadow
        guard shadow.alpha * ground > 0 else { return nil }
        return PaintShadow(dx: shadow.dx * shadowScale * scale, dy: -shadow.dy * shadowScale * scale, blur: abs(shadow.blur * shadowScale * scale), color: SIMD4(0, 0, 0, Float(min(shadow.alpha * ground, 1))))
    }

    /// How a shape is planned: its kind's operations, the transform from its own space to the frame's, its
    /// alpha, what it is drawn inside, the shadow it casts in the picture's pixels, and whether its marks are
    /// flattened first.
    private struct Planned {
        var ops: [PaintOp] = []
        var transform: CGAffineTransform = .identity
        var opacity = 1.0
        var clips: [FramePlan.Mask] = []
        var shadow: PaintShadow?
        var layered = false
        /// Its glow, as light cast at no offset in the picture's pixels; nil for a shape with none, or none showing.
        var glow: PaintShadow? = nil
        /// For a form: how near it stands, the distance along the line of sight its sheet is set at under a camera.
        var near: Double? = nil
        /// For a mesh: its own space into the world, which places it at its true place, under a camera or not.
        var solid: Transform3? = nil
        /// For a mesh or art over one: the step of the size it is drawn at, which what is kept of it is kept at.
        var step = 1
    }

    /// What an actor is drawn inside at `t`, as `clip` narrows a context: each outline of its own `clip` and every
    /// group's above it as it stands then, then each line of its own `trace` and every group's, the traced shape's
    /// outline cut to what its `draw` has reached and stroked `trace_width` wide. Nil where `clip` answers false,
    /// which leaves nothing of the actor to draw.
    private func masks(of a: Actor, at t: Double, memo: WobbleMemo?) -> [FramePlan.Mask]? {
        // Art over a mesh is cut to its `clip` in its flat plane before it is lifted (`meshArtOutline`), so the
        // painter has no clip of its own to cut it by.
        var own = a.clip
        if case .shape(let n)? = a.target, formPlaces[n]?.isArt == true { own = nil }
        if own == nil, a.trace == nil, a.parent == nil { return [] }
        var outlines = own.map { [$0] } ?? []
        var lines = a.trace.map { [$0] } ?? []
        var up = a.parent
        while let i = up {
            if let c = groups[i].clip { outlines.append(c) }
            if let l = groups[i].trace { lines.append(l) }
            up = groups[i].parent
        }
        var out: [FramePlan.Mask] = []
        for n in outlines {
            guard let parts = clipParts(n, t, wobbled: true, memo: memo) else { return nil }
            out.append(FramePlan.Mask(shape: n, parts: parts.map { FramePlan.Mask.Part(path: $0.path, rule: $0.rule, shape: $0.shape) }))
        }
        for (n, width) in lines {
            let share = drawn(actors[n], t, pose: actors[n].frame["draw"] == nil ? nil : framePose(actors[n], t)?.0)
            guard share > 0, var (path, _) = frameOutline(n, t, wobbled: true, memo: memo) else { return nil }
            if share < 1 {
                guard let part = PathMeasure(path).trimmed(to: share) else { return nil }
                path = part
            }
            let paint = (actors[n].shape as? Outlined)?.paint
            let line = path.copy(strokingWithWidth: width, lineCap: paint?.cap ?? .round, lineJoin: paint?.join ?? .round, miterLimit: 10)
            out.append(FramePlan.Mask(shape: n, width: width, path: line, rule: .winding))
        }
        return out
    }

    /// How a shape is planned at `t`: nil where nothing of it is drawn because the
    /// shape is not posed, is dark, has typed nothing or stands inside a shape that is not in the frame, which is
    /// no item at all. It stands as its kind's marks, with the style's shadow where it casts one: in the
    /// picture's pixels, where Core Graphics' offset counts up and the picture's counts down, so a shadow written
    /// as falling below falls down the picture. A kind that is not composited fades and casts for itself, in
    /// its own marks.
    /// `settingType` false leaves a line of type where it stands, for a thing that stands in the world, whose
    /// baseline falls on no row of the picture's pixels.
    private func planned(of a: Actor, at t: Double, toPixels: CGAffineTransform, ground: Double, shadowScale: Double, scale: Double, fade: Double, castsShadow: Bool, memo: WobbleMemo?, settingType: Bool = true, lens: FormLens? = nil) throws -> Planned? {
        // Nothing stands in a group that is not in the frame, which is asked once a pass however many it holds.
        if let i = a.parent, groupPose(i, t) == nil { return nil }
        guard let (posed, since) = a.parent == nil ? pose(a, t) : framePose(a, t), let shape = framedShape(a, posed) else { return nil }
        var p = posed
        if fade != 1 { p.alpha *= fade }
        if a.blink != nil || a.parent != nil, dark(a, t) { return nil }
        let shown = typed(a, t)
        if shown == 0 { return nil }
        guard let clips = masks(of: a, at: t, memo: memo) else { return nil }
        // Nothing of it is drawn: an item with no marks.
        guard p.alpha > 0 || !shape.composited else { return Planned(opacity: 0) }
        let frame = shapeFrame(a, p, since: since, at: t, shown: shown, scale: scale, memo: memo)
        // A form is drawn from its outline on the picture, worked out from its use's joints through the camera.
        if case .shape(let n)? = a.target, formPlaces[n] != nil {
            guard let drawn = formDrawn(n, p, at: t, lens: lens ?? formLens(at: t)) else { return nil }
            var f = frame
            f.w = drawn.w; f.h = drawn.h; f.restW = drawn.w
            f.path = drawn.path; f.away = drawn.away; f.wobble = nil; f.geometry = 1
            let ops: [PaintOp]
            ops = try Scene.formOps(drawn, f, env)
            // A mesh casts none of the style's shadow: its surface is drawn where it stands in depth.
            let cast = a.shadow && castsShadow && drawn.solid == nil ? frameShadow(ground: ground, shadowScale: shadowScale, scale: scale) : nil
            return Planned(ops: ops, transform: drawn.transform, opacity: p.alpha, clips: clips, shadow: cast,
                           layered: FramePlan.way(ops, opacity: p.alpha, shadow: cast) == .layered, near: drawn.sheet, solid: drawn.solid, step: drawn.surface?.step ?? 1)
        }
        var m = p.isPlain
            ? CGAffineTransform(translationX: p.x, y: p.y).rotated(by: p.tilt * .pi / 180)
            : p.frameMatrix(group: false)
        let ops = try shape.ops(frame, env)
        // Its glow, in the picture's pixels as the style's shadow is: the amount a `frame.glow` gives in place of the
        // written one, and none at all at 0.
        let glow = a.glow.flatMap { g -> PaintShadow? in
            var amount = g.amount
            if case .number(let d)? = p.framed[slot: FrameSlot.glow] { amount = d }
            guard amount > 0 else { return nil }
            return PaintShadow(dx: 0, dy: 0, blur: g.blur * shadowScale * scale, color: MetalPainter.flat(g.ink, opacity: amount), light: true)
        }
        guard shape.composited else { return Planned(ops: ops, transform: m, clips: clips, glow: glow) }
        if settingType, let word = shape as? Word, word.setAsType(frame) {
            // Core Text sets a line of type with its baseline on a whole pixel of the picture, the next one
            // down from where it was asked for, and a line that stands between two reads as another weight.
            // Only an upright line: one that is turned is set where it stands.
            let device = m.concatenating(toPixels)
            if device.b == 0, device.c == 0, device.d > 0, toPixels.d > 0 {
                let y = device.d * word.baseline(h: frame.h) + device.ty
                m = m.concatenating(CGAffineTransform(translationX: 0, y: ((y - 1e-4).rounded(.up) - y) / toPixels.d))
            }
        }
        let cast = a.shadow && castsShadow ? frameShadow(ground: ground, shadowScale: shadowScale, scale: scale) : nil
        return Planned(ops: ops, transform: m, opacity: p.alpha, clips: clips, shadow: cast, layered: FramePlan.way(ops, opacity: p.alpha, shadow: cast) == .layered, glow: glow)
    }

    /// Shape `n`'s light edge at `t` as one stroke: its outline as it stands in the
    /// frame, cut to what its `draw` has revealed, in the palette's `edge` at the shape's alpha times the edge's
    /// tone, with the shift in the frame the style's edge offset moves it by. Nil while the shape is not drawn.
    private func edgeOp(_ n: Int, at t: Double, memo: WobbleMemo?) -> (op: PaintOp, shift: CGAffineTransform)? {
        let a = actors[n]
        guard let outlined = a.shape as? Outlined, let (p, _) = framePose(a, t), p.alpha > 0, !dark(a, t), typed(a, t) != 0 else { return nil }
        let share = drawn(a, t, pose: p)
        guard share > 0, var (path, _) = frameOutline(n, t, wobbled: true, memo: memo) else { return nil }
        if share < 1 {
            guard let part = PathMeasure(path).trimmed(to: share) else { return nil }
            path = part
        }
        let paint = p.tint.map(outlined.paint.tinted) ?? outlined.paint
        let lines = lineScale(a, p, t)
        guard let color = (try? env.style.color("edge", p.alpha * lines.tone))?.pulled(by: a.pull) else { return nil }
        let style = StrokeStyle(width: paint.fill == nil ? paint.width * lines.frame : lines.edge, cap: paint.cap, join: paint.join)
        return (.stroke(path, style, ink: .color(color), box: .zero, lineSpace: nil), CGAffineTransform(translationX: lines.offset[0], y: lines.offset[1]))
    }
}

extension Pile {
    func surface(at t: Double) throws -> IOSurface? {
        try MetalPainter.surface(store: paintStore) { try plan(at: t, scale: 1, ground: true) }
    }

    /// The pile's frame at `t`, `scale` times its size: the black it stands on, unless `ground` is false, the tray,
    /// and each window in landing order, the survivors over what is thrown clear from the snap, its flat over its
    /// own shadow and its numeral inside its outline.
    func plan(at t: Double, scale: Double, ground: Bool) throws -> FramePlan {
        let W = env.width, H = env.height
        let px = scale == 1 ? (width: Int(W), height: Int(H)) : try pixels(scale: scale)
        var plan = FramePlan(width: W, height: H, pixels: px)
        if scale != 1 { plan.toPixels = CGAffineTransform(scaleX: Double(px.width) / W, y: Double(px.height) / H) }
        let box = CGSize(width: W, height: H)
        if ground {
            let whole = CGPath(rect: CGRect(x: 0, y: 0, width: W, height: H), transform: nil)
            plan.items.append(FramePlan.Item(source: .ground, ops: [.fill(whole, rule: .winding, ink: .color(CGColor(gray: 0, alpha: 1)), box: box)], route: .direct))
        }
        let tray = trayOps(t)
        if !tray.isEmpty { plan.items.append(FramePlan.Item(source: .tray, ops: tray, route: .direct)) }
        let order = t < snap ? Array(wins.indices) : wins.indices.filter { wins[$0].slot == nil } + wins.indices.filter { wins[$0].slot != nil }
        for i in order {
            guard let p = pose(i, t) else { continue }
            var inside: [PaintOp] = []
            if let n = p.numeral, let k = wins[i].slot {
                // A line AppKit draws in a top-down space stands with its top at the point given and its
                // baseline the face's ascent below that.
                let text = NSAttributedString(string: "\(k + 1)", attributes: [.font: numeralFont])
                let size = text.size()
                let glyphs = lineGlyphs(CTLineCreateWithAttributedString(text), font: numeralFont as CTFont,
                                        x0: -Double(size.width) / 2 * n.scale, y0: p.bar / 2 + (Double(numeralFont.ascender) - Double(size.height) / 2) * n.scale, scale: n.scale)
                let letters = glyphOutline(glyphs)
                if !letters.isEmpty, let color = ink.copy(alpha: n.alpha) { inside.append(.fill(letters, rule: .winding, ink: .color(color), box: box)) }
            }
            // The window's shadow is written 14 px up Core Graphics' own space, which counts up the picture.
            let shadow = PaintShadow(dx: 0, dy: -14 * scale, blur: 36 * scale, color: SIMD4(0, 0, 0, 0.5))
            let m = CGAffineTransform(translationX: p.cx, y: p.cy).rotated(by: p.angle * .pi / 180).scaledBy(x: p.scale, y: p.scale)
            plan.items.append(FramePlan.Item(source: .pile(i), place: Transform3(m), ops: Window.ops(w: p.w, h: p.h, radius: p.radius, bar: p.bar, fill: wins[i].color, shadow: shadow, inside: inside), opacity: p.alpha, route: .direct))
        }
        return plan
    }

    /// The deck's canvas at `t`, opening from a line across the tray's middle to the whole tray: inside the opening,
    /// the ground's color and its lines, down and then across.
    private func trayOps(_ t: Double) -> [PaintOp] {
        let open = outCubic((t - (snap - 0.04)) / 0.3)
        if open <= 0 { return [] }
        let tx = tray[0], ty = tray[1], tw = tray[2], th = tray[3]
        let h = th * open
        let rect = CGRect(x: tx, y: ty + (th - h) / 2, width: tw, height: h)
        let box = rect.size
        let opening = CGPath(rect: rect, transform: nil)
        let period = 36.0, thick = 1.5
        let down = CGMutablePath(), across = CGMutablePath()
        var x = tx + period / 2
        while x < tx + tw { down.addRect(CGRect(x: x, y: ty, width: thick, height: th)); x += period }
        var y = ty + period / 2
        while y < ty + th { across.addRect(CGRect(x: tx, y: y, width: tw, height: thick)); y += period }
        let line = Fill.color(rgb(env.style.ground.line))
        return [
            .beginClip(opening, rule: .winding),
            .fill(opening, rule: .winding, ink: .color(rgb(env.style.ground.color)), box: box),
            .fill(down, rule: .winding, ink: line, box: box),
            .fill(across, rule: .winding, ink: line, box: box),
            .endClip,
        ]
    }
}
