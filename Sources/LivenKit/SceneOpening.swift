import AppKit
import LivenEngine

// The first phase of reading a movie, before the `expand` mark: what the file says at its top level, and its cast
// members' uses expanded into the movie's own groups and shapes. Each is a static function that returns what the
// initializer assigns, since nothing of the scene is usable until all its stored properties are set, which happens
// only at the end of the build phase.
extension Scene {
    /// What a movie says before any of its things are read: its values worked out through Bingo where it uses
    /// any, its markers, the readers its acts are read by, and the settings that stand for the whole movie.
    struct Opening {
        /// The movie read through Bingo's pass; nil where it uses no Bingo and is read as written.
        var read: BingoValues.Read?
        /// The top level the rest is read from: the pass's where there was one, else the file.
        var table: Table
        var scope: Bingo.Scope
        var beats: [String: Double]
        var acts: ActReader
        var clearAt: Double?
        var physics: PhysicsSettings
        var stills: [String: Double]
        var poster: Double?
        var shutter: Shutter?
        /// The movie's own top-level `jaunt`, nil where it writes none.
        var jaunt: Double?
        /// The movie's own top-level `real`, nil where it writes none.
        var real: Double?
        /// The camera's moves, the movie's or each shot's, their views not yet resolved.
        var movieTrack: CameraTrack?
        var shotTracks: [Int: CameraTrack]
    }

    static func opening(_ file: Table, _ env: Env) throws -> Opening {
        try file.only(["size", "fps", "style", "beats", "stills", "poster", "shutter", "samples", "template", "group", "shape", "cells", "clear", "end", "choreography", "state", "go", "bingo", "physics", "data", "narration", "shots", "shot", "scene", "diagram", "expression", "light", "camera", "material", "jaunt", "real"])
        _ = try NarrationSettings.read(file.values)
        // A file that uses Bingo has its values worked out first; one that uses none is read as it is written.
        env.standing = try Scene.standingCarriage(file.values, env)
        let read = BingoValues.uses(file.values, catalog: env.catalog, standing: env.standing) ? try BingoValues.scene(file, env) : nil
        let t = read?.table ?? file
        // A scene that uses no Bingo still has the shared names, for `liven bingo --eval` against it; a shared file
        // that does not read fails only the scenes that use Bingo.
        let scope = read?.scope ?? {
            let written = Set(((file.values["beats"] as? [String: Any]) ?? [:]).keys)
            let shared = (try? env.sharedProgram()).flatMap { try? Bingo.Program().over($0, leaving: written) } ?? Bingo.Program()
            var scope = Bingo.Scope(program: shared, frame: (env.width, env.height), lists: env.data.lists, style: env.style)
            scope.shots = env.shots?.lengths
            scope.light = env.light
            return scope
        }()
        var beats: [String: Double] = [:]
        if let b = try t.table("beats") {
            for k in b.values.keys { beats[k] = try b.require(k, try b.number(k)) }
        }
        // The readers of a thing's acts, which read its times against these markers.
        let acts = ActReader(env: env, beats: beats, jaunt: env.style.motion.jaunt)
        // A movie's ground is drawn shot by shot, so nothing clears it.
        let clearAt = env.shots != nil ? nil : try acts.time(t, "clear") ?? beats["snap"]
        let physics = try PhysicsSettings.read(try t.table("physics"))
        var stills: [String: Double] = [:]
        if let s = try t.table("stills") {
            for k in s.values.keys {
                guard !k.isEmpty, k.allSatisfy({ $0 == "_" || ($0.isASCII && ($0.isLetter || $0.isNumber)) }) else {
                    throw LivenError("\(s.here(k)): a still's name is letters, digits and `_`")
                }
                stills[k] = try s.require(k, try acts.time(s, k))
            }
        }
        let poster = try acts.time(t, "poster")
        let shutter = try Shutter.read(t)
        let jaunt = try Jaunt.read(t)
        acts.actJaunt = jaunt ?? env.style.motion.jaunt
        if let poster, !poster.isFinite || poster < 0 {
            throw LivenError("`poster` is \(poster): it is the moment an exported movie shows as its poster, a beat's name or seconds from 0")
        }
        // A camera's moves read their times here, where the markers are known, a shot's in its shot's own time.
        // A view a camera names is a set's, so they are kept here and the views resolved once the uses are expanded.
        var movieTrack: CameraTrack?
        var shotTracks: [Int: CameraTrack] = [:]
        if let shots = env.shots {
            for k in env.shotCameras.keys.sorted() {
                shotTracks[k] = try CameraTrack.read(env.shotCameras[k]!, start: shots.shots[k].start, beats: shots.beats(ofShot: k, scene: beats), env: env, scope: scope, namespace: shots.shots[k].name)
            }
        } else if let camera = env.camera {
            movieTrack = try CameraTrack.read(camera, start: 0, beats: beats, env: env, scope: scope)
        }
        return Opening(read: read, table: t, scope: scope, beats: beats, acts: acts, clearAt: clearAt, physics: physics, stills: stills,
                       poster: poster, shutter: shutter, jaunt: jaunt, real: try Real.read(t), movieTrack: movieTrack, shotTracks: shotTracks)
    }

    /// The movie's own expressions, each a face table its sprites name as they name their set's.
    static func movieExpressions(_ t: Table) throws -> [String: Table] {
        var expressions: [String: Table] = [:]
        if let named = try t.table("expression") {
            for name in named.values.keys.sorted() {
                if name == FaceSet.rest { throw LivenError("\(named.here(name)): a movie may not define `rest`, each person's own resting face") }
                try FaceSet.checkName(name, at: named.here(name), what: "expression")
                expressions[name] = try named.require(name, try named.table(name))
            }
        }
        return expressions
    }

    /// A cast member's use becomes a group and the cast member's shapes, where the use stood: the movie's shapes and
    /// groups with every use expanded, what a `hide` formula left out swept away with everything in it, and the
    /// whole sorted by `z`. `out` is what was left out, by name, with the formula that left it out.
    static func expandCast(_ t: Table, read: BingoValues.Read?, env: Env, beats: [String: Double], templates: Table?, picture: String?, jaunt: Double?) throws -> (expanded: CastMembers.Expanded, out: [String: String]) {
        // A file read through Bingo's pass has its `each` copied out there: what it gives is what is read.
        let written = try read.map { $0.shapes } ?? Templates.castings(t.tables("shape").enumerated().map { env.shots?.trued(shape: $1, at: $0) ?? $1 }, templates: templates)
        let ownGroups = try read.map { $0.groups.mapValues(\.values) } ?? (t.table("group")?.values.compactMapValues { $0 as? [String: Any] } ?? [:])
        // The params each use's gos ease, read raw before the uses are expanded, so a param a go eases moves.
        var goParams: [String: [CastMembers.GoParams]] = [:]
        for g in try t.tables("go") {
            guard let use = g.values["use"] as? String else { continue }
            // A table under a key names a held use of the use, and holds the params the go eases of it.
            let table = g.values["params"] as? [String: Any] ?? [:]
            let eased = table.keys.filter { !(table[$0] is [String: Any]) }.sorted()
            let held = table.compactMapValues { ($0 as? [String: Any])?.keys.sorted() }
            goParams[use, default: []].append(CastMembers.GoParams(path: g.path, params: eased, to: g.values["to"] as? String, held: held))
        }
        // A cast member drawn alone in a pose is gone to it by its one use, `<member>#1`, so the params the pose sets move.
        if let picture, env.alone != nil, picture != "rest",
           let member = written.lazy.compactMap({ $0.values["cast-member"] as? String }).first {
            goParams["\(member)#1", default: []].append(CastMembers.GoParams(path: "go", params: [], to: picture))
        }
        var expanded = try CastMembers.expand(written, copies: read?.copies ?? [], groups: ownGroups, env: env, beats: beats, diagrams: try t.tables("diagram").enumerated().map { env.shots?.trued(diagram: $1, at: $0) ?? $1 },
                                              goParams: goParams, jaunt: jaunt)
        // What a `hide` formula left out goes with everything in it: a movie's thing in a part or a slot of a use
        // that is left out, and every group and shape whose `in` reaches one.
        var out = (read?.leftOut ?? [:]).merging(expanded.leftOut) { first, _ in first }
        if !out.isEmpty {
            // A movie read without the Bingo pass has its groups as written: they may stand in a left-out part too.
            let movieGroups: [String: [String: Any]] = read.map { $0.groups.mapValues(\.values) } ?? ownGroups
            sweep(&expanded, out: &out, movieGroups: movieGroups)
        }
        // A `z` puts a shape, a use, a part or a group in its place among the things beside it (`DrawOrder`).
        try CastMembers.sortByZ(&expanded, groups: ownGroups, templates: templates)
        return (expanded, out)
    }

    /// Sweeps into `out` every group and shape whose `in` reaches a thing already there, and takes them, and the
    /// faces, heads and poses of the uses among them, out of `expanded`.
    private static func sweep(_ expanded: inout CastMembers.Expanded, out: inout [String: String], movieGroups: [String: [String: Any]]) {
        var within: [String: String] = [:]
        for (name, g) in expanded.groups { if let up = g.values["in"] as? String { within[name] = up } }
        for (name, g) in movieGroups { if let up = g["in"] as? String { within[name] = up } }
        var reached: [String: String?] = [:]
        func why(_ name: String) -> String? {
            if let known = reached[name] { return known }
            reached[name] = .some(nil)
            let found = out[name] ?? within[name].flatMap(why)
            reached[name] = .some(found)
            return found
        }
        for name in Array(expanded.groups.keys) + Array(movieGroups.keys) where out[name] == nil {
            if let w = within[name].flatMap(why) { out[name] = w }
        }
        for name in out.keys { expanded.groups[name] = nil; expanded.liveParams[name] = nil }
        // A use swept with what it stood in has no face, head or poses.
        expanded.faces.removeAll { out[$0.use] != nil }
        expanded.heads.removeAll { out[$0.use] != nil }
        expanded.poses.removeAll { out[$0.use] != nil }
        var keep: [Int] = []
        for (n, s) in expanded.shapes.enumerated() {
            if let up = s.values["in"] as? String, let w = why(up) {
                if let id = s.values["id"] as? String { out[id] = w }
                continue
            }
            keep.append(n)
        }
        if keep.count < expanded.shapes.count {
            let to = Dictionary(uniqueKeysWithValues: keep.enumerated().map { ($1, $0) })
            expanded.shapes = keep.map { expanded.shapes[$0] }
            expanded.indices = keep.map { expanded.indices[$0] }
            expanded.copies = keep.map { expanded.copies[$0] }
            expanded.forms = keep.map { expanded.forms[$0] }
            expanded.takenShapes = Set(expanded.takenShapes.compactMap { to[$0] })
            expanded.diagramShapes = Set(expanded.diagramShapes.compactMap { to[$0] })
            expanded.heldShapes = Set(expanded.heldShapes.compactMap { to[$0] })
        }
    }
}
