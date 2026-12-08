import CoreGraphics
import Foundation
import LivenEngine
import simd

/// A movie's camera as it is written: what a movie's `[camera]` or a shot's `[shot.<name>.camera]` states. A movie
/// that states none is flat and is drawn as it always was. Its points are the world's: x right, y up and z toward
/// the viewer, with the frame laid on z = 0, its left edge at x = 0 and its bottom at y = 0.
///
/// Like the light, it is read once before the shots are lifted and before any formula is worked out, a shot's keys
/// laid over the movie's. A key left out takes its default, which makes a bare `[camera]` see the frame face on and
/// fill the picture with it: the flat picture is where every camera starts.
struct SceneCamera: @unchecked Sendable {
    enum Kind: String {
        case perspective, orthographic
    }

    /// Where it stands, as written.
    var at: SIMD3<Double>?
    /// The point it looks at, as written.
    var look: SIMD3<Double>?
    /// Its focal length in millimeters, as on 35 mm film across the frame's longer side, as written.
    var lens: Double?
    /// Its roll in degrees, counter-clockwise, as written.
    var roll: Double?
    var kind: Kind?
    /// Its aperture, the blur in px at 1080 of what stands far behind its focus; 0 or nil, everything sharp.
    var aperture: Double?
    /// The distance from the camera along its line of sight that stands sharp; nil, the distance to its `look`.
    var focus: Double?
    /// A set's view it takes its keys from, as written: `<sprite>.<view>`.
    var view: String?
    /// Its moves as written, one table each, in the file's order.
    var moves: [[String: Any]] = []
    /// Its `frame` formulas as written, by key.
    var frame: [String: Any] = [:]
    /// The table it was read from: `camera`, or `shot.<name>.camera`.
    var path: String
    /// Whether a shot wrote keys of its own over the movie's.
    var own = false
    /// Whether its `move` is written as a list of tables, not one.
    var listed = false

    /// The keys a camera's table takes.
    static let keys = ["at", "look", "lens", "roll", "kind", "view", "aperture", "focus", "move", "frame"]
    /// The keys with one value, each fixed where it is written.
    static let fixedKeys = ["at", "look", "lens", "roll", "kind", "view", "aperture", "focus"]
    /// The keys a camera's move takes: when, how long and by what curve, and where the camera arrives.
    static let moveKeys = ["at", "dur", "ease", "to", "look", "lens", "roll", "view", "aperture", "focus"]
    /// What a move may give: one of these, or it goes nowhere.
    static let arrivalKeys = ["to", "look", "lens", "roll", "view", "aperture", "focus"]
    /// The keys a camera's `frame` formulas set.
    static let frameKeys = ["at", "look", "lens", "roll", "aperture", "focus"]

    static let defaultLens = 50.0

    /// The movie's camera and each shot's, read from a scene's values before its shots are lifted. A shot's table
    /// stands over the movie's key by key, its `move` taking the place of the movie's; a shot that states none takes
    /// the movie's, which may be none, and a shot a real camera films has none. `frame` is the frame's width and
    /// height.
    static func read(_ values: [String: Any], shots: Shots?, frame: (Double, Double)) throws -> (movie: SceneCamera?, shots: [Int: SceneCamera]) {
        let written = values["camera"]
        if written != nil, !(written is [String: Any]) {
            throw LivenError("`camera` is a table: `[camera]`, with where it stands (`at`), what it looks at (`look`) and its `lens`")
        }
        let movieTable = written as? [String: Any]
        let movie = try movieTable.map { try read(Table($0, path: "camera"), frame: frame) }
        var byShot: [Int: SceneCamera] = [:]
        if let shots {
            let shotTables = (values["shot"] as? [String: Any]) ?? [:]
            for (i, shot) in shots.shots.enumerated() where shot.kind.drawn {
                let table = (shotTables[shot.name] as? [String: Any]) ?? [:]
                guard let own = table["camera"] else {
                    if let movie { byShot[i] = movie }
                    continue
                }
                guard let ownTable = own as? [String: Any] else {
                    throw LivenError("`shot.\(shot.name).camera` is a table: `[shot.\(shot.name).camera]`")
                }
                // The shot's own keys are checked as written, then read laid over the movie's.
                try check(Table(ownTable, path: "shot.\(shot.name).camera"))
                let merged = (movieTable ?? [:]).merging(ownTable) { $1 }
                var camera = try read(Table(merged, path: "shot.\(shot.name).camera"), frame: frame)
                camera.own = true
                byShot[i] = camera
            }
        }
        return (movie, byShot)
    }

    /// The refusals a camera's own keys meet before they are read: an unknown key, a formula anywhere but its
    /// `frame` table, a move that is no table or arrives nowhere, and a `frame` key no formula sets.
    static func check(_ t: Table) throws {
        try t.only(keys)
        for key in fixedKeys {
            if let s = t.values[key] as? String, BingoValues.isExpression(s) {
                throw LivenError("\(t.here(key)) is fixed where it is written, so it takes a value, not `=`: a camera's values in time are a `move`'s or `[\(t.path).frame]`'s")
            }
        }
        for (k, move) in try moveTables(t).enumerated() {
            let m = Table(move, path: t.values["move"] is [String: Any] ? "\(t.path).move" : "\(t.path).move[\(k)]")
            try m.only(moveKeys)
            for key in m.values.keys.sorted() {
                if let s = m.values[key] as? String, BingoValues.isExpression(s) {
                    throw LivenError("\(m.here(key)) takes a value, not `=`: a camera is read before any formula is worked out, and `[\(t.path).frame]` is where it takes one")
                }
            }
            guard arrivalKeys.contains(where: { m.has($0) }) else {
                throw LivenError("`\(m.path)` gives none of `to`, `look`, `lens`, `roll`, `view`, `aperture` and `focus`: a camera's move says where it arrives")
            }
        }
        if let frame = t.values["frame"] {
            guard let table = frame as? [String: Any] else {
                throw LivenError("\(t.here("frame")) is a table of formulas: `[\(t.path).frame]`")
            }
            for key in table.keys.sorted() where !frameKeys.contains(key) {
                throw LivenError("`\(t.path).frame.\(key)` is not a key a camera's formula sets (known: \(frameKeys.joined(separator: ", ")))")
            }
        }
    }

    /// A camera's `move` as tables: one table, or a list of them.
    static func moveTables(_ t: Table) throws -> [[String: Any]] {
        guard let v = t.values["move"] else { return [] }
        if let one = v as? [String: Any] { return [one] }
        guard let list = v as? [Any], list.allSatisfy({ $0 is [String: Any] }) else {
            throw LivenError("\(t.here("move")) is a camera's move, one table or a list of them: `move = { at = 1.0, to = [540, 900, 700] }`")
        }
        return list.map { $0 as! [String: Any] }
    }

    static func read(_ t: Table, frame: (Double, Double)) throws -> SceneCamera {
        try check(t)
        var camera = SceneCamera(path: t.path)
        func point(_ key: String, _ what: String) throws -> SIMD3<Double>? {
            guard t.has(key) else { return nil }
            guard let p = try? t.numbers(key, count: [3]) else {
                throw LivenError("\(t.here(key)) is \(what), three numbers in the world, `[x, y, z]`: x right, y up and z toward the viewer")
            }
            return SIMD3(p[0], p[1], p[2])
        }
        camera.at = try point("at", "where the camera stands")
        camera.look = try point("look", "the point the camera looks at")
        camera.lens = try t.number("lens")
        if let lens = camera.lens, !(lens > 0 && lens.isFinite) {
            throw LivenError("\(t.here("lens")) is a focal length in millimeters, as on 35 mm film across the frame's longer side, so more than 0")
        }
        camera.roll = try t.number("roll")
        camera.aperture = try readAperture(try t.number("aperture"), at: t.here("aperture"))
        camera.focus = try readFocus(try t.number("focus"), at: t.here("focus"))
        if let word = try t.string("kind") {
            guard let kind = Kind(rawValue: word) else {
                throw LivenError("\(t.here("kind")) is \"\(word)\": a camera's kind is \"perspective\" or \"orthographic\"")
            }
            camera.kind = kind
        }
        camera.view = try t.string("view")
        camera.moves = try moveTables(t)
        camera.listed = t.values["move"] is [Any]
        camera.frame = (t.values["frame"] as? [String: Any]) ?? [:]
        // A view gives the keys left out, so only a camera with none is known to look at where it stands.
        if camera.view == nil {
            let rest = camera.rest(width: frame.0, height: frame.1)
            if SceneCamera.sightless(rest.at, rest.look) {
                throw LivenError("\(t.here("at")) is where \(t.here("look")) is, or nearer to it than \(SceneCamera.leastSight) px: a camera looks from one point at another")
            }
        }
        return camera
    }

    /// An aperture as written: 0 or more, the blur in px at 1080 of what stands far behind the focus.
    static func readAperture(_ value: Double?, at here: String) throws -> Double? {
        guard let value else { return nil }
        guard value >= 0, value.isFinite else {
            throw LivenError("\(here) is \(value): an aperture is 0 or more, the blur in px at 1080 of what stands far behind the focus, 0 keeping everything sharp")
        }
        return value
    }

    /// A focus as written: a distance from the camera along its line of sight, more than 0.
    static func readFocus(_ value: Double?, at here: String) throws -> Double? {
        guard let value else { return nil }
        guard value > 0, value.isFinite else {
            throw LivenError("\(here) is \(value): a focus is a distance from the camera along its line of sight, in px of the world, so more than 0")
        }
        return value
    }

    /// The camera at rest, before any move: each key as written or at its default. It looks at the frame's middle
    /// through a 50 mm lens from straight in front, as far back as lays 36 mm of film across the frame's longer side
    /// on z = 0, so the frame fills the picture.
    func rest(width: Double, height: Double) -> (at: SIMD3<Double>, look: SIMD3<Double>, lens: Double, roll: Double, kind: Kind) {
        let lens = self.lens ?? Self.defaultLens
        let look = self.look ?? SIMD3(width / 2, height / 2, 0)
        let at = self.at ?? SIMD3(width / 2, height / 2, max(width, height) * lens / Lens.filmWidth)
        return (at, look, lens, roll ?? 0, kind ?? .perspective)
    }

    /// The engine's camera for these values, for a frame `width` by `height`, seeing a world that rests inside
    /// `world`. The far limit is four times as far as the farthest corner of that box is from the eye, and never
    /// less than the frame's diagonal; the near limit is the far one over 50,000. Neither is written.
    static func camera(at: SIMD3<Double>, look: SIMD3<Double>, lens: Double, roll: Double, kind: Kind, width: Double, height: Double, world: Box3) -> Camera {
        let eye = Point3(at), target = Point3(look)
        let reach = world.corners.map { eye.distance(to: $0) }.max() ?? 0
        let far = max(4 * reach, (width * width + height * height).squareRoot())
        let near = far / nearRatio
        let perspective = Lens.perspective(focalLength: lens, aspect: width / height)
        var optics = perspective
        if kind == .orthographic, case .perspective(let field) = perspective {
            // What a lens of that focal length sees at the distance it looks from.
            optics = .orthographic(height: 2 * eye.distance(to: target) * tan(field / 2))
        }
        // A roll is reduced to one turn first, so a huge one is the turn it ends on rather than one that overflows.
        return Camera(eye: eye, target: target, up: .up, lens: optics, near: near, far: far, roll: roll.truncatingRemainder(dividingBy: 360) * .pi / 180)
    }

    /// The least distance a camera may stand from what it looks at, in px: nearer, an orthographic camera's picture
    /// is too small to hold anything and a line of sight has no sure direction.
    static let leastSight = 1e-3

    /// Whether a camera at `at` looking at `look` stands too near it to see (`leastSight`).
    static func sightless(_ at: SIMD3<Double>, _ look: SIMD3<Double>) -> Bool {
        let d = at - look
        return !((d.x * d.x + d.y * d.y + d.z * d.z).squareRoot() >= leastSight)
    }

    /// How many times farther than its near limit a camera's far limit is.
    static let nearRatio = 50_000.0

    /// What `liven check` says of a movie's cameras: the movie's kind and lens, or the view that gives what it does
    /// not write, or the first shot's where the movie states none, and how many shots write keys of their own.
    static func summary(movie: SceneCamera?, shots: [Int: SceneCamera]) -> String? {
        let own = shots.values.filter(\.own).count
        guard let shown = movie ?? shots.keys.sorted().first.flatMap({ shots[$0] }) else { return nil }
        let lens = shown.lens ?? defaultLens
        let mm = lens == lens.rounded() ? String(Int(lens)) : String(lens)
        var line: String
        if let view = shown.view, shown.kind == nil || shown.lens == nil {
            // A view gives the kind and the lens the table leaves out, and they are the set's to say.
            line = "camera: the view `\(view)`" + (shown.lens == nil ? "" : ", \(mm) mm")
        } else {
            line = "camera: \((shown.kind ?? .perspective).rawValue), \(mm) mm"
        }
        if let aperture = shown.aperture, aperture > 0 {
            line += ", aperture \(Self.shown(aperture)), focus " + (shown.focus.map { "at \(Self.shown($0)) px" } ?? "at its look")
        }
        if movie == nil { line += ", in shots alone" }
        if own > 0 { line += own == 1 ? ", 1 shot has its own" : ", \(own) shots have their own" }
        return line
    }
}

extension SceneCamera {
    /// A number as `liven check` says it: whole where it is whole.
    static func shown(_ d: Double) -> String { d == d.rounded() && abs(d) < 1e15 ? String(Int(d)) : String(d) }
}

/// One move of a camera, its time read: when it starts in the camera's own time, how long it runs, its curve and
/// where the camera arrives. A key it does not give stays where it rests.
struct CameraMove {
    var at: Double
    var dur: Double
    var ease: Curve?
    var to: SIMD3<Double>?
    var look: SIMD3<Double>?
    var lens: Double?
    var roll: Double?
    var aperture: Double?
    var focus: Double?
    /// A set's view it goes to, as written.
    var view: String?
}

/// A camera in time: its written values, its moves in time order and its `frame` formulas, kept to be worked out
/// in each frame. Its own time is the movie's for a movie's camera and runs from its shot's start for a shot's, as
/// a shot's things run.
struct CameraTrack: @unchecked Sendable {
    var written: SceneCamera
    /// The movie's time its own time runs from: 0, or its shot's start.
    var start: Double
    var moves: [CameraMove] = []
    var frame: [String: Bingo.Kept] = [:]

    /// A camera's values at a moment.
    struct Values {
        var at: SIMD3<Double>
        var look: SIMD3<Double>
        var lens: Double
        var roll: Double
        var kind: SceneCamera.Kind
        /// The blur in px at 1080 of what stands far behind the focus; 0, everything sharp.
        var aperture: Double = 0
        /// The distance that stands sharp; nil while it follows the distance to `look`.
        var focus: Double?

        /// The distance that stands sharp: the one given, or the distance from the camera to what it looks at.
        var focusDistance: Double {
            if let focus { return focus }
            let d = look - at
            return (d.x * d.x + d.y * d.y + d.z * d.z).squareRoot()
        }
    }

    /// The readers a camera's formula may call: where a thing stands in the world, never on its own plane.
    static let worldReaders: Set<String> = ["joint", "joint_turn", "joint_frame", "world"]

    /// Why a camera's formula may not call `what` of `name`.
    static func refusal(_ what: String, _ name: String) -> String {
        switch what {
        case "at", "size", "tilt":
            return "`\(what)('\(name)')` reads a thing on its own plane, which says nothing of where it stands in depth: a camera reads where a thing stands with `world('\(name)')`, or a part's joint with `joint('<part>')`"
        case "joint_seen":
            return "`joint_seen('\(name)')` is a joint as the camera sees it, which a camera cannot read of itself: read where it stands with `joint('\(name)')`"
        default:
            return "a camera's formula reads the time and where a thing stands in the world, by `world`, `joint`, `joint_turn` and `joint_frame`, and not `\(what)('\(name)')`"
        }
    }

    /// Whether a camera's formula reads the scene, a thing or a route, and so is worked out only once things are made.
    static func readsWorld(_ kept: Bingo.Kept) -> Bool { kept.readsThings || kept.readsRoutes }

    /// Whether any of its formulas reads the scene.
    var readsWorld: Bool { frame.values.contains(where: CameraTrack.readsWorld) }

    /// How a camera's formulas are worked out.
    enum Reading {
        /// Not at all: the camera as its moves alone leave it, which is what a read of the camera gives while its own
        /// formulas are being worked out.
        case moves
        /// Those that read nothing of the scene; one that reads a thing or a route keeps what the moves gave, as
        /// when the movie is read and its things are not yet made.
        case unread
        /// All of them, a read of the scene answered by the closure.
        case scene((Bingo.Read, Bingo.Kept) throws -> Bingo.Value)
    }

    /// `camera` with its moves' times read and its formulas kept. `beats` are the markers its moves' times may
    /// name, in its own time, and `scope` what its formulas read; `namespace` the shot whose things a shot's camera
    /// names as its things name each other.
    static func read(_ camera: SceneCamera, start: Double, beats: [String: Double], env: Env, scope: Bingo.Scope, namespace: String? = nil) throws -> CameraTrack {
        var track = CameraTrack(written: camera, start: start)
        for (k, table) in camera.moves.enumerated() {
            let m = Table(table, path: camera.listed ? "\(camera.path).move[\(k)]" : "\(camera.path).move")
            guard let written = m.values["at"] else {
                throw LivenError("`\(m.path)` gives no `at`: a camera's move says when it starts, seconds or a marker's name")
            }
            let at: Double
            if let d = Table.double(written) {
                at = d
            } else if let s = written as? String {
                at = try Scene.seconds(s, beats: beats, env: env, at: m.here("at"))
            } else {
                throw LivenError("\(m.here("at")) is a time: seconds, or a marker's name")
            }
            let dur = try m.number("dur", or: env.style.motion.move)
            guard dur >= 0, dur.isFinite else { throw LivenError("\(m.here("dur")) is 0 or more: its seconds") }
            func point(_ key: String, _ what: String) throws -> SIMD3<Double>? {
                guard m.has(key) else { return nil }
                guard let p = try? m.numbers(key, count: [3]) else {
                    throw LivenError("\(m.here(key)) is \(what), three numbers in the world, `[x, y, z]`: x right, y up and z toward the viewer")
                }
                return SIMD3(p[0], p[1], p[2])
            }
            var move = CameraMove(at: at, dur: dur, ease: try Curve.read(m.values["ease"], at: "\(m.path).ease"))
            move.to = try point("to", "where the camera arrives")
            move.look = try point("look", "the point the camera comes to look at")
            move.lens = try m.number("lens")
            if let lens = move.lens, !(lens > 0 && lens.isFinite) {
                throw LivenError("\(m.here("lens")) is a focal length in millimeters, so more than 0")
            }
            move.roll = try m.number("roll")
            move.aperture = try SceneCamera.readAperture(try m.number("aperture"), at: m.here("aperture"))
            move.focus = try SceneCamera.readFocus(try m.number("focus"), at: m.here("focus"))
            move.view = try m.string("view")
            track.moves.append(move)
        }
        // In time order, moves written at one time in the file's.
        track.moves = track.moves.enumerated().sorted { ($0.element.at, $0.offset) < ($1.element.at, $1.offset) }.map(\.element)
        for key in camera.frame.keys.sorted() {
            let path = "\(camera.path).frame.\(key)"
            guard let s = camera.frame[key] as? String, BingoValues.isExpression(s) else {
                throw LivenError("`\(path)` is \(BingoValues.shown(camera.frame[key]!)): a value under `frame` is a formula, written `= …`, worked out in each frame")
            }
            let kept: Bingo.Kept
            do {
                kept = try Bingo.Kept(text: s, scope: scope, path: path, namespace: namespace)
            } catch let failure as Bingo.Failure {
                throw LivenError("`\(path)` is `\(s)`: \(failure)")
            }
            for call in kept.reads() where call.name.isEmpty && Bingo.ownReaders.contains(call.what) {
                throw LivenError("`\(path)` is `\(s)`: \(Bingo.readsOwnThing(call.what))")
            }
            for call in kept.reads() where !worldReaders.contains(call.what) {
                throw LivenError("`\(path)` is `\(s)`: \(refusal(call.what, call.name))")
            }
            track.frame[key] = kept
        }
        // Where it rests, and at each move's two ends, it is a camera: its formulas give values and it looks from
        // one point at another through a lens. A formula that reads a thing is checked once the things are made,
        // at every frame of its stretch (`Scene.sweepCameras`).
        let ends: [Double] = [0] + track.moves.flatMap { [$0.at, $0.at + $0.dur] }
        for local in ends {
            _ = try track.values(at: local, width: env.width, height: env.height, strict: true)
        }
        return track
    }

    /// The camera's values at `local`, a time of its own: each key at rest, then eased by each move that gives it,
    /// in time order, from where the key stood to where the move arrives, then set by its `frame` formula, whose
    /// `pose` is what the moves gave, as `reading` says. Strict is the read of the movie, where a formula that fails,
    /// or gives no camera, is refused; in a draw such a formula's key keeps what the moves gave.
    func values(at local: Double, width: Double, height: Double, strict: Bool, reading: Reading = .unread) throws -> Values {
        let rest = written.rest(width: width, height: height)
        var v = Values(at: rest.at, look: rest.look, lens: rest.lens, roll: rest.roll, kind: rest.kind, aperture: written.aperture ?? 0, focus: written.focus)
        for m in moves where local > m.at || (m.dur == 0 && local >= m.at) {
            let raw = m.dur > 0 ? min(1, (local - m.at) / m.dur) : 1
            let u = m.ease?.value(raw) ?? inOutCubic(raw)
            if let to = m.to { v.at += (to - v.at) * u }
            if let look = m.look { v.look += (look - v.look) * u }
            if let lens = m.lens { v.lens += (lens - v.lens) * u }
            if let roll = m.roll { v.roll += (roll - v.roll) * u }
            if let aperture = m.aperture { v.aperture += (aperture - v.aperture) * u }
            // A focus eased from where it stood, which follows the camera's look until a focus is given.
            if let focus = m.focus { v.focus = v.focusDistance + (focus - v.focusDistance) * u }
        }
        // A move that brings the camera to where it looks leaves no line of sight: refused when the movie is read.
        if SceneCamera.sightless(v.at, v.look), strict {
            throw LivenError("`\(written.path)` stands where it looks at \(local) s: a camera looks from one point at another")
        }
        if frame.isEmpty { return v }
        if case .moves = reading { return v }
        let moved = v
        func worked(_ key: String, _ pose: Bingo.Value) throws -> Bingo.Value? {
            guard let kept = frame[key] else { return nil }
            let read: (Bingo.Read) throws -> Bingo.Value
            switch reading {
            case .moves: return nil
            case .unread:
                if CameraTrack.readsWorld(kept) { return nil }
                read = { r in throw LivenError(CameraTrack.refusal(r.what, r.name)) }
            case .scene(let answer):
                read = { try answer($0, kept) }
            }
            do {
                return try kept.evaluate(t: local, pose: pose, read: read, strict: strict)
            } catch {
                guard strict else { return nil }
                throw LivenError("`\(kept.path)` is `\(kept.text)`: \(error)")
            }
        }
        func point(_ key: String, _ now: SIMD3<Double>) throws -> SIMD3<Double> {
            guard let value = try worked(key, .point3(now.x, now.y, now.z)) else { return now }
            if case .point3(let x, let y, let z) = value, x.isFinite, y.isFinite, z.isFinite { return SIMD3(x, y, z) }
            guard strict else { return now }
            throw LivenError("`\(written.path).frame.\(key)` gives \(value): a camera's `\(key)` is a point in the world, `[x, y, z]`")
        }
        func number(_ key: String, _ now: Double) throws -> Double {
            guard let value = try worked(key, .number(now)) else { return now }
            if case .number(let d) = value, d.isFinite { return d }
            guard strict else { return now }
            throw LivenError("`\(written.path).frame.\(key)` gives \(value): a camera's `\(key)` is a number")
        }
        v.at = try point("at", v.at)
        v.look = try point("look", v.look)
        v.lens = try number("lens", v.lens)
        v.roll = try number("roll", v.roll)
        let aperture = try number("aperture", v.aperture)
        if aperture >= 0 {
            v.aperture = aperture
        } else if strict {
            throw LivenError("`\(written.path).frame.aperture` gives \(aperture) at \(local) s: an aperture is 0 or more")
        }
        if frame["focus"] != nil {
            let focus = try number("focus", v.focusDistance)
            if focus > 0 {
                v.focus = focus
            } else if strict {
                throw LivenError("`\(written.path).frame.focus` gives \(focus) at \(local) s: a focus is a distance from the camera, so more than 0")
            }
        }
        if !(v.lens > 0) {
            if strict { throw LivenError("`\(written.path).frame.lens` gives \(v.lens) at \(local) s: a focal length is more than 0") }
            v.lens = moved.lens
        }
        if SceneCamera.sightless(v.at, v.look) {
            if strict { throw LivenError("`\(written.path)` stands where it looks at \(local) s: a camera looks from one point at another") }
            v.at = moved.at
            v.look = moved.look
        }
        return v
    }
}

extension Scene {
    /// The plane of every thing that says nothing of where it stands: the picture plane, the world's z = 0.
    static let picturePlane = Int.min

    /// The camera the frame at `t` is seen by: the movie's, or in a movie with shots the one of the shot `t` is in,
    /// its keys over the movie's. Nil where none is stated, and for a shot a real camera films: the picture is flat.
    func camera(at t: Double) -> Camera? {
        guard let v = cameraValues(at: t) else { return nil }
        return SceneCamera.camera(at: v.at, look: v.look, lens: v.lens, roll: v.roll, kind: v.kind, width: env.width, height: env.height, world: worldBox)
    }

    /// The focus the frame at `t` is painted with: nil where no camera sees it or its aperture is 0.
    func focus(at t: Double) -> FramePlan.Focus? {
        guard let v = cameraValues(at: t), v.aperture > 0 else { return nil }
        return FramePlan.Focus(distance: v.focusDistance, aperture: v.aperture)
    }

    /// The values of the camera the frame at `t` is seen by, as `camera(at:)` says which.
    func cameraValues(at t: Double) -> CameraTrack.Values? {
        guard let written = writtenCamera(at: t) else { return nil }
        let track = (env.shots != nil ? shotCameraTracks[env.shots!.shot(at: t)] : cameraTrack) ?? CameraTrack(written: written, start: 0)
        let rest = track.written.rest(width: env.width, height: env.height)
        func worked(_ reading: CameraTrack.Reading) -> CameraTrack.Values {
            (try? track.values(at: t - track.start, width: env.width, height: env.height, strict: false, reading: reading))
                ?? CameraTrack.Values(at: rest.at, look: rest.look, lens: rest.lens, roll: rest.roll, kind: rest.kind, aperture: track.written.aperture ?? 0, focus: track.written.focus)
        }
        guard track.readsWorld else { return worked(.unread) }
        // A read of the camera made while its own formulas are worked out gives it as its moves alone leave it, and
        // is kept nowhere: the loop it would close is refused when the movie is read (`checkCameraReads`).
        if workingCamera { return worked(.moves) }
        // Kept for the pass by time: a camera that reads a thing costs that thing's pose, or its use's skeleton.
        guard let memo = PoseMemo.current else { return workingOn { worked(cameraReading(at: t)) } }
        let key = PoseMemo.CameraKey(scene: ObjectIdentifier(self), t: t.bitPattern)
        if let known = memo.cameras[key] { return known }
        let values = workingOn { worked(cameraReading(at: t)) }
        memo.cameras[key] = values
        return values
    }

    /// Whether a camera sees the frame at `t`, answered of what was written and never by working a formula out:
    /// whether there is one is fixed when the movie is read, so asking it costs nothing and reads no thing.
    func seenByCamera(at t: Double) -> Bool { writtenCamera(at: t) != nil }

    /// The camera as written that the frame at `t` is seen by: the movie's, or in a movie with shots the shot's,
    /// or the bare one a member in depth is seen by where none is stated. Nil where the frame is flat.
    private func writtenCamera(at t: Double) -> SceneCamera? {
        if let shots = env.shots {
            let k = shots.shot(at: t)
            if let written = env.shotCameras[k] { return written }
            return impliedCamera && shots.shots[k].kind.drawn ? SceneCamera(path: "camera") : nil
        }
        return env.camera ?? (impliedCamera ? SceneCamera(path: "camera") : nil)
    }

    /// The cameras' stirs in the movie's time: each move's stretch, and for a camera with a formula that is not
    /// still, where what its formulas read stirs when they read things and not the clock, and else its whole time,
    /// its shot's stretch. Nil where a camera stirs the whole movie.
    var cameraStirs: [ClosedRange<Double>]? {
        var all: [ClosedRange<Double>] = []
        func add(_ track: CameraTrack, shot: Shots.Shot?, key: Int) -> Bool {
            for m in track.moves { all.append((track.start + m.at)...(track.start + m.at + m.dur)) }
            let moving = track.frame.values.filter { !$0.still }
            guard !moving.isEmpty else { return true }
            // A camera that follows a thing stirs where the thing does, so when the thing stops the camera stops.
            if !moving.contains(where: { $0.readsClock }), case .some(.some(let read)) = cameraReadSpans[key] {
                all += read
                return true
            }
            guard let shot else { return false }
            all.append(shot.start...max(shot.start, shot.end))
            return true
        }
        if let shots = env.shots {
            for (k, track) in shotCameraTracks where !add(track, shot: shots.shots[k], key: k) { return nil }
        } else if let cameraTrack, !add(cameraTrack, shot: nil, key: Scene.movieCamera) {
            return nil
        }
        return all
    }

    /// Whether the movie, or any shot of it, is seen by a camera: one it states, or the bare one a member in depth
    /// is seen by where none is stated (`impliedCamera`).
    var hasCamera: Bool { statesCamera || impliedCamera }

    /// Whether the movie, or any shot of it, states a camera.
    var statesCamera: Bool { env.camera != nil || !env.shotCameras.isEmpty }

    /// The frame set down square to `camera` at the distance `w` along its line of sight, a unit of the frame a
    /// unit of the picture: the frame's coordinates, x right and y down, into the world, by the camera's own right
    /// and up, its roll among them, about the point `w` ahead of its eye. The frame's rect so placed fills the
    /// picture exactly, whatever the camera. It is how the picture's own things stand under a camera, the ground,
    /// a card, a scrim and a pip's window, each of which is the picture's and not the world's.
    static func facing(_ camera: Camera, at w: Double, width: Double, height: Double) -> Transform3 {
        let (r, u, f) = camera.axes
        let k: Double
        switch camera.lens {
        case .perspective(let field): k = w * tan(field / 2) * 2 / height
        case .orthographic(let tall): k = tall / height
        }
        let origin = camera.eye + f * w - r * (k * width / 2) + u * (k * height / 2)
        return Transform3(simd_double4x4(columns: (
            SIMD4(r.vector * k, 0),
            SIMD4(-u.vector * k, 0),
            SIMD4(f.vector * k, 0),
            SIMD4(origin.vector, 1)
        )))
    }
}
