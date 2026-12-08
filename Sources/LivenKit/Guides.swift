import CoreGraphics
import LivenEngine

/// What `--guides` draws over a frame: each path's anchors and the control points that pull its curves, and each
/// move's `along` as the line it travels. Everything is in the frame's coordinates as the frame stands at one moment,
/// so the canvas's point editing can draw and pick from the very geometry a still shows.
public struct Guides: Equatable {
    /// One point of a path's outline: the anchor the outline passes through, and the controls on either side of it
    /// that pull the curves into and out of it. A line has none; a quadratic's one control is the outgoing control of
    /// its start and the incoming control of its end.
    public struct Point: Equatable {
        public var anchor: CGPoint
        public var incoming: CGPoint?
        public var outgoing: CGPoint?
        public init(anchor: CGPoint, incoming: CGPoint? = nil, outgoing: CGPoint? = nil) {
            self.anchor = anchor
            self.incoming = incoming
            self.outgoing = outgoing
        }
    }

    /// A `path` written with `d`, by where the scene file writes it (nil for one a cast member file holds), with its points
    /// subpath by subpath. A closed subpath whose last point comes back to its first lists that point once.
    public struct Path: Equatable {
        public var address: SceneFile.Address?
        public var subpaths: [[Point]]
    }

    /// A move along a path, by where the scene file writes the thing that moves, as the line it travels.
    public struct Track: Equatable {
        public var address: SceneFile.Address?
        public var points: [CGPoint]
    }

    public var paths: [Path] = []
    public var tracks: [Track] = []
    /// A text written by hand (`pen = "hand"`), by where the scene file writes it, with its pen path in the frame:
    /// each stroke the line the pen travels, in the order it is written.
    public struct Pen: Equatable {
        public var address: SceneFile.Address?
        public var strokes: [[CGPoint]]
    }
    public var pens: [Pen] = []

    /// Where a thing moved by a `frame` formula or a simulation goes over the whole scene, by where the scene file
    /// writes it and which copy of its `each` it is (nil for a thing written once): where it stands in the frame at
    /// every frame, frame `k` at `k / fps`, nil where it is not in the frame or the bake has not reached. Drawn as a
    /// line with a tick at each frame, so its speed reads from the ticks' spacing, and a ring where it is at the
    /// moment the guides are drawn for.
    public struct Course: Equatable {
        public var address: SceneFile.Address?
        public var copy: Int?
        public var points: [CGPoint?]
        /// The frame of the moment the guides are drawn for.
        public var now: Int

        public init(address: SceneFile.Address?, copy: Int?, points: [CGPoint?], now: Int) {
            self.address = address
            self.copy = copy
            self.points = points
            self.now = now
        }

        /// How many frames it is in the frame at: the ticks drawn.
        public var ticks: Int { points.reduce(0) { $0 + ($1 == nil ? 0 : 1) } }
    }
    public var courses: [Course] = []

    /// Where a path stands in a frame: its outline in its box's space, the transform from that space to the frame,
    /// and whether the outline is a move's `d` rather than the path's own.
    public struct Place {
        public let data: PathData
        public let transform: CGAffineTransform
        public let morphed: Bool
    }

    public init(paths: [Path] = [], tracks: [Track] = [], pens: [Pen] = [], courses: [Course] = []) {
        self.paths = paths
        self.tracks = tracks
        self.pens = pens
        self.courses = courses
    }

    /// The color guides are drawn in, whatever the style: they are not part of the scene.
    public static let color = CGColor(srgbRed: 1, green: 0.1, blue: 0.75, alpha: 1)

    /// The points of path data as written in its own space, placed by `transform`.
    static func points(_ data: PathData, _ transform: CGAffineTransform) -> [[Point]] {
        data.subpaths.map { sub in
            var out = [Point(anchor: sub.start.applying(transform))]
            for s in sub.segments {
                switch s {
                case .line(let p):
                    out.append(Point(anchor: p.applying(transform)))
                case .quad(let c, let p):
                    out[out.count - 1].outgoing = c.applying(transform)
                    out.append(Point(anchor: p.applying(transform), incoming: c.applying(transform)))
                case .cubic(let c1, let c2, let p):
                    out[out.count - 1].outgoing = c1.applying(transform)
                    out.append(Point(anchor: p.applying(transform), incoming: c2.applying(transform)))
                }
            }
            if sub.closed, out.count > 1, let last = out.last, hypot(last.anchor.x - out[0].anchor.x, last.anchor.y - out[0].anchor.y) < 1e-6 {
                out[0].incoming = last.incoming
                out.removeLast()
            }
            return out
        }
    }

    /// Draws the guides into `ctx`, which is in the frame's coordinates; `pixel` is one pixel of the image in them, so
    /// the hairlines and dots are the same size in a still of any scale.
    func draw(_ ctx: CGContext, pixel: Double) {
        ctx.saveGState()
        ctx.setStrokeColor(Guides.color)
        ctx.setFillColor(Guides.color)
        ctx.setLineWidth(pixel)
        func dot(_ p: CGPoint, _ r: Double) {
            ctx.fillEllipse(in: CGRect(x: p.x - r * pixel, y: p.y - r * pixel, width: 2 * r * pixel, height: 2 * r * pixel))
        }
        for track in tracks where track.points.count > 1 {
            ctx.addLines(between: track.points)
            ctx.strokePath()
        }
        for course in courses { Guides.draw(course, ctx, pixel: pixel) { $0 } }
        // A pen path: each stroke a line, a dot where the pen touches down, and a ring where it lifts.
        for pen in pens {
            for stroke in pen.strokes where !stroke.isEmpty {
                if stroke.count > 1 {
                    ctx.addLines(between: stroke)
                    ctx.strokePath()
                }
                dot(stroke[0], 3)
                let end = stroke[stroke.count - 1]
                ctx.strokeEllipse(in: CGRect(x: end.x - 3 * pixel, y: end.y - 3 * pixel, width: 6 * pixel, height: 6 * pixel))
            }
        }
        for path in paths {
            for sub in path.subpaths {
                for p in sub {
                    for c in [p.incoming, p.outgoing].compactMap({ $0 }) {
                        ctx.move(to: p.anchor)
                        ctx.addLine(to: c)
                        ctx.strokePath()
                        dot(c, 2)
                    }
                }
                for p in sub { dot(p.anchor, 3.5) }
            }
        }
        ctx.restoreGState()
    }
}

extension Guides {
    /// Draws `course` into `ctx`, whose points `map` takes from the frame's coordinates to the context's; `pixel` is
    /// one pixel of the image in the context's units. A hairline through each run of frames it is in the frame at, a
    /// tick across it at each frame, and a ring where it is now. The still and the canvas both draw it here.
    public static func draw(_ course: Course, _ ctx: CGContext, pixel: Double, map: (CGPoint) -> CGPoint) {
        let v = course.points.map { $0.map(map) }
        ctx.saveGState()
        ctx.setLineDash(phase: 0, lengths: [])
        ctx.setStrokeColor(Guides.color)
        ctx.setFillColor(Guides.color)
        ctx.setLineWidth(pixel)
        var run: [CGPoint] = []
        for p in v + [nil] {
            if let p {
                run.append(p)
            } else {
                if run.count > 1 {
                    ctx.addLines(between: run)
                    ctx.strokePath()
                }
                run = []
            }
        }
        // A tick across the line at each frame, square to the way it is going; a dot where it is not moving.
        let half = 3 * pixel
        for (k, p) in v.enumerated() {
            guard let p else { continue }
            let before = k > 0 ? v[k - 1] : nil, after = k + 1 < v.count ? v[k + 1] : nil
            let a = before ?? p, b = after ?? p
            let dx = Double(b.x - a.x), dy = Double(b.y - a.y), d = hypot(dx, dy)
            if d < 1e-9 {
                ctx.fillEllipse(in: CGRect(x: p.x - pixel, y: p.y - pixel, width: 2 * pixel, height: 2 * pixel))
                continue
            }
            let nx = -dy / d * half, ny = dx / d * half
            ctx.move(to: CGPoint(x: Double(p.x) - nx, y: Double(p.y) - ny))
            ctx.addLine(to: CGPoint(x: Double(p.x) + nx, y: Double(p.y) + ny))
        }
        ctx.strokePath()
        if course.now < v.count, let p = v[course.now] {
            ctx.setLineWidth(1.5 * pixel)
            ctx.strokeEllipse(in: CGRect(x: p.x - 5 * pixel, y: p.y - 5 * pixel, width: 10 * pixel, height: 10 * pixel))
        }
        ctx.restoreGState()
    }
}

public extension Drawing {
    /// The frame at `t` as `image(at:scale:ground:)` draws it, with its guides over it when `guides` is true.
    func image(at t: Double, scale: Double, ground: Bool, guides: Bool) throws -> CGImage {
        let base = try image(at: t, scale: scale, ground: ground)
        guard guides else { return base }
        let marks = self.guides(at: t)
        guard !marks.paths.isEmpty || !marks.tracks.isEmpty || !marks.pens.isEmpty || !marks.courses.isEmpty else { return base }
        let ctx = try makeCanvas(env.width, env.height, pixels: (base.width, base.height))
        ctx.saveGState()
        // The canvas is flipped to the frame's coordinates; the image is laid in the pixels' own.
        ctx.concatenate(ctx.ctm.inverted())
        ctx.draw(base, in: CGRect(x: 0, y: 0, width: base.width, height: base.height))
        ctx.restoreGState()
        marks.draw(ctx, pixel: env.width / Double(base.width))
        guard let image = ctx.makeImage() else { throw LivenError("could not make the frame at t = \(t)") }
        return image
    }
}

extension Scene {
    /// The guides at `t`: every `path` written with `d` that is in the frame and not hidden, at its outline then,
    /// and every move along a path, wherever the thing that moves is at `t`. Under a camera each is where the
    /// picture shows it: a path's and a pen's points through how the camera sees the thing's plane, a track's
    /// through the plane the thing's `at` moves in.
    public func guides(at t: Double) -> Guides {
        var out = Guides()
        for (n, a) in actors.enumerated() {
            guard !hidden(a), let place = place(a, t) else { continue }
            out.paths.append(Guides.Path(address: a.address, subpaths: shown(Guides.points(place.data, place.transform), of: .shape(n), at: t)))
        }
        for (n, a) in actors.enumerated() where !hidden(a) && a.draws.contains(where: \.hand) {
            guard let strokes = penStrokes(a, t) else { continue }
            out.pens.append(Guides.Pen(address: a.address, strokes: shown(strokes, of: .shape(n), at: t)))
        }
        for a in groups + actors where !hidden(a) {
            for m in a.moves {
                guard let along = m.along else { continue }
                let leave = m.at + a.index * m.stagger
                // A thing under a clock starts the move at its first pass's scene time.
                let begins = a.underClock ? firstPassScene(leave, for: a) : leave
                let start = begins.flatMap { pose(a, $0) }.map { ($0.0.x, $0.0.y) } ?? (a.x, a.y)
                let length: Double
                switch along {
                case .data(let measure): length = measure.length
                case .shape(_, let measure, _, _): length = measure.length
                }
                let steps = max(16, min(400, Int(length / 3)))
                let parent = a.parent.map { framePose(groups[$0], t)?.0 ?? restFrame(groups[$0]) }
                let moves = a.target.flatMap { seen($0, at: t)?.moves }
                let points = (0...steps).compactMap { k -> CGPoint? in
                    let q = travel(along, Double(k) / Double(steps), from: start, parent: a.parent, at: t)
                    var p = CGPoint(x: q.x, y: q.y)
                    if let g = parent {
                        let f = Scene.mapped(Pose(x: q.x, y: q.y, w: 1, h: 1, tilt: 0), through: g, group: false)
                        p = CGPoint(x: f.x, y: f.y)
                    }
                    return moves.map { Scene.shown(p, through: $0) } ?? p
                }
                out.tracks.append(Guides.Track(address: a.address, points: points))
            }
        }
        for x in groups.indices.map(Target.group) + actors.indices.map(Target.shape) where !hidden(actor(x)) {
            if let course = course(x, now: t) { out.courses.append(course) }
        }
        out.courses += routeCourses(at: t, only: nil)
        return out
    }

    /// The courses of every thing written at `address`, one for each copy of its `each`, at the moment `t`: what the
    /// canvas draws for the selected thing. Empty for a thing moved by its acts alone.
    public func courses(_ address: SceneFile.Address, at t: Double) -> [Guides.Course] {
        let targets = groups.indices.filter { groups[$0].address == address }.map(Target.group)
            + actors.indices.filter { actors[$0].address == address }.map(Target.shape)
        return targets.compactMap { course($0, now: t) }
            + routeCourses(at: t, only: address)
    }

    /// Each route as a course seen at `t`, a tick every `Scene.routeTick` px along it from its first point and one
    /// at its end, or only the route written at `only`.
    func routeCourses(at t: Double, only: SceneFile.Address?) -> [Guides.Course] {
        let lens = formLens(at: t)
        return routes.keys.sorted().compactMap { name -> Guides.Course? in
            guard let n = routeShapes[name], let route = routes[name], !hidden(actors[n]) else { return nil }
            if let only, actors[n].address != only { return nil }
            let count = Int((route.length / Scene.routeTick).rounded(.down))
            let ds = (0...count).map { Double($0) * Scene.routeTick } + (route.length > Double(count) * Scene.routeTick + 1e-9 ? [route.length] : [])
            let points = ds.map { d -> CGPoint? in lens.seen(route.point(at: d))?.point }
            return Guides.Course(address: actors[n].address, copy: actors[n].copy?.index, points: points, now: 0)
        }
    }

    /// How far apart a route's ticks stand as a course, px.
    static let routeTick = 100.0

    /// Where the thing `x` stands in the frame at every frame, read from its runs: a thing whose `frame` formula
    /// writes `at`, where the sweep found it, taken through its group's place at that frame; a simulated thing,
    /// where the bake has it, and where its acts hold it before the handover. Nil for a thing moved by neither.
    /// Under a camera each point is where the picture of its own frame shows it, and a thing simulated in depth is
    /// seen at its depth, where the camera of that frame sees it.
    func course(_ x: Target, now t: Double) -> Guides.Course? {
        let a = actor(x)
        let fps = env.fps
        var points: [CGPoint?]
        if a.frame["at"]?.isEmpty == false, let at = run(x, key: "at") {
            points = at.values.enumerated().map { k, v in
                guard case .point(let px, let py)? = v else { return nil }
                guard let i = a.parent else { return CGPoint(x: px, y: py) }
                guard let g = framePose(groups[i], Double(k) / fps)?.0 else { return nil }
                let f = Scene.mapped(Pose(x: px, y: py, w: 1, h: 1, tilt: 0), through: g, group: false)
                return CGPoint(x: f.x, y: f.y)
            }
        } else if let i = a.simulation {
            let reached = bakedUntil
            if hasCamera, simulation!.things[i].physics.depth {
                // In the frame's own space, so in the world by the frame's one rule: x across, y up, z toward the eye.
                let h = env.height
                points = (0..<frames).map { k in
                    let s = Double(k) / fps
                    guard s <= reached + 1e-9, let p = framePose(a, s)?.0 else { return nil }
                    let place = simulatedPlace(i, at: s).map { CGPoint(x: $0.x, y: $0.y) } ?? CGPoint(x: p.x, y: p.y)
                    let world = Point3(Double(place.x), h - Double(place.y), -depthNow(x, at: s))
                    return formLens(at: s).seen(world)?.point
                }
                let now = Int((t * fps + 1e-9).rounded(.down))
                return Guides.Course(address: a.address, copy: a.copy?.index, points: points, now: max(0, min(points.count - 1, now)))
            }
            points = (0..<frames).map { k in
                let s = Double(k) / fps
                guard s <= reached + 1e-9 else { return nil }
                if let p = simulatedPlace(i, at: s) { return CGPoint(x: p.x, y: p.y) }
                return framePose(a, s).map { CGPoint(x: $0.0.x, y: $0.0.y) }
            }
        } else {
            return nil
        }
        if hasCamera {
            points = points.enumerated().map { k, p in
                guard let p, let s = seen(x, at: Double(k) / fps) else { return p }
                return Scene.shown(p, through: s.moves)
            }
        }
        let now = Int((t * fps + 1e-9).rounded(.down))
        return Guides.Course(address: a.address, copy: a.copy?.index, points: points, now: max(0, min(points.count - 1, now)))
    }

    /// Where the `path` at `address`, written with `d`, stands at `t`: its outline then, in its box's space, and the
    /// transform that lays the box in the frame, on the path's own plane under a camera. Nil for anything else and
    /// for one not in the frame. The canvas's point editing draws and picks with it, through the outline's `seen`
    /// under a camera, as `--guides` does.
    public func pathPlace(_ address: SceneFile.Address, at t: Double) -> Guides.Place? {
        actors.first { $0.address == address }.flatMap { place($0, t) }
    }

    /// Whether the shape at `address` is a text written by hand: a `draw` with `pen = "hand"`, its own or a move's.
    public func writesByHand(_ address: SceneFile.Address) -> Bool {
        actors.contains { $0.address == address && $0.shape is Word && $0.draws.contains(where: \.hand) }
    }

    /// The pen path of the text at `address`, written by hand, where it stands in the frame at `t`; nil for anything
    /// else, and under a camera where the picture shows it. The canvas draws it over a selected text as `--guides`
    /// does.
    public func penPath(_ address: SceneFile.Address, at t: Double) -> [[CGPoint]]? {
        actors.firstIndex { $0.address == address && $0.draws.contains(where: \.hand) }.flatMap { n in
            penStrokes(actors[n], t).map { shown($0, of: .shape(n), at: t) }
        }
    }

    /// A path's points where the picture at `t` shows them: through how the camera sees the plane `x` lies on. As
    /// they are at a flat moment.
    private func shown(_ subpaths: [[Guides.Point]], of x: Target, at t: Double) -> [[Guides.Point]] {
        guard let s = seen(x, at: t)?.plane else { return subpaths }
        func at(_ p: CGPoint) -> CGPoint { Scene.shown(p, through: s) ?? p }
        return subpaths.map { $0.map { Guides.Point(anchor: at($0.anchor), incoming: $0.incoming.map(at), outgoing: $0.outgoing.map(at)) } }
    }

    /// A pen's strokes where the picture at `t` shows them, as `shown(_:of:at:)` shows a path's points.
    private func shown(_ strokes: [[CGPoint]], of x: Target, at t: Double) -> [[CGPoint]] {
        guard let s = seen(x, at: t)?.plane else { return strokes }
        return strokes.map { $0.compactMap { Scene.shown($0, through: s) } }
    }

    /// A text written by hand: its pen path's strokes where they stand in the frame at `t`, a letter wiped on
    /// giving none. Nil for anything else and for a text not in the frame.
    func penStrokes(_ a: Actor, _ t: Double) -> [[CGPoint]]? {
        guard let word = a.shape as? Word, let (p, _) = framePose(a, t) else { return nil }
        let place = p.isPlain ? CGAffineTransform(translationX: p.x, y: p.y).rotated(by: p.tilt * .pi / 180) : p.frameMatrix(group: false)
        let shown = typed(a, t).flatMap { $0 < word.text.count ? $0 : nil }
        return word.handLetters(h: p.h, shown: shown).flatMap { letter in
            letter.pen.strokes.map { s in s.points.map { $0.applying(place) } }
        }
    }

    private func place(_ a: Actor, _ t: Double) -> Guides.Place? {
        guard let shape = a.shape as? PathShape, shape.op == nil, let (p, _) = framePose(a, t) else { return nil }
        guard shape.box.width > 0, shape.box.height > 0 else { return nil }
        let box = CGAffineTransform(translationX: -p.w / 2, y: -p.h / 2).scaledBy(x: p.w / shape.box.width, y: p.h / shape.box.height)
        // Laid as the drawing lays it: by its center and tilt where the pose is plain, by its whole placement where not.
        let transform = p.isPlain
            ? box.concatenating(CGAffineTransform(rotationAngle: p.tilt * .pi / 180)).concatenating(CGAffineTransform(translationX: p.x, y: p.y))
            : box.concatenating(p.frameMatrix(group: false))
        return Guides.Place(data: p.outline ?? shape.data, transform: transform, morphed: p.outline != nil)
    }
}
