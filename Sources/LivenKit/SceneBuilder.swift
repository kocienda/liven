import AppKit
import LivenEngine

// The build phase of reading a movie, between the `expand` and `build` marks: where every group and shape stands at
// rest, its anchors and marks settled, its acts read, and the states, gos and simulation made of them. It is a value
// of its own, one stage a method, because nothing of the scene is usable until all its stored properties are set, and
// these stages are what set most of them; the initializer reads what they leave behind.
extension Scene {
    final class Builder {
        let t: Table
        let env: Env
        let acts: ActReader
        let read: BingoValues.Read?
        var expanded: CastMembers.Expanded
        let out: [String: String]
        let templates: Table?
        let picture: String?
        let writtenJaunt: Double?
        let settings: PhysicsSettings
        let motion: Style.Motion
        let compiles: Bool
        var movieTrack: CameraTrack?
        var shotTracks: [Int: CameraTrack]

        init(table: Table, env: Env, acts: ActReader, read: BingoValues.Read?, expanded: CastMembers.Expanded, out: [String: String], templates: Table?, picture: String?,
             jaunt: Double?, physics: PhysicsSettings, movieTrack: CameraTrack?, shotTracks: [Int: CameraTrack], compiles: Bool) {
            self.t = table
            self.env = env
            self.acts = acts
            self.read = read
            self.expanded = expanded
            self.out = out
            self.templates = templates
            self.picture = picture
            self.writtenJaunt = jaunt
            self.settings = physics
            self.motion = env.style.motion
            self.compiles = compiles
            self.movieTrack = movieTrack
            self.shotTracks = shotTracks
        }

        // What the stages share, each set by the stage that makes it and read by those after it.
        var groupRest: [Rest] = []
        var groupNames: [String] = []
        var groupCastMembers: [String?] = []
        var groupRigs: [CastMembers.Rig?] = []
        var groupLines: [CastMemberFile.Lines?] = []
        /// Each group's place in the list by its name, the first of a name.
        var groupIndex: [String: Int] = [:]
        var markDone = Set<Int>(), markBusy = Set<Int>()
        var distances: [Double?] = []
        var hazeOf: [Int: Double] = [:]
        var shapeRest: [Rest] = []
        var ids: [String: Int] = [:]
        var shadeDepths: [Int: Double] = [:]
        /// The shapes some `trace` names, whose `draw` needs no stroke.
        var traced: Set<Int> = []
        var routeWorlds: [String: Route] = [:]
        var routeShapeIndex: [String: Int] = [:]
        var groupJaunts: [Double?] = []
        var groupMaterials: [String?] = []
        /// The jaunt and the material name a thing in each group takes where it writes none: the group's own, else the
        /// nearest group's above it, worked out once for every group rather than walked up for each thing.
        var jauntsUp: [Double?] = []
        var materialsUp: [String?] = []
        var groups: [Actor] = []
        var namingNotes: [String] = []
        /// What the file writes once, noted once, however many copies its `each`, or a group's, makes of it.
        var noted: Set<SceneFile.Address> = []
        var actors: [Actor] = []
        var stateReading: StateReading!
        var states: (goes: [SceneSchedule.Go], notes: [String], rigNotes: [String], paramGos: [String: [String: [ParamTrack.Go]]]) = ([], [], [], [:])
        var goes: [SceneSchedule.Go] = []
        var simulation: Simulation?
        var tracks: [Int: [String: ParamTrack]] = [:]

        /// Each face shape's wobble, which the scene keeps (`Scene.wobbleGiven`).
        var wobbleGiven: [Int: (name: String?, rank: Double?)] = [:]

        func run() throws {
            try readGroups()
            try settleSets()
            try resolveCameras()
            try readDistances()
            try stackTexts()
            try buildShapes()
            try settleAnchors()
            try readLookups()
            try readGroupActs()
            try readShapeActs()
            try readStates()
            try checkActs()
            try finishActs()
        }

        func readGroups() throws {
            let leftOutGroups = Set(out.keys)

            // The groups, in name order (those written under `[group]` and those the cast members' uses made), and then
            // which is in which.
            do {
                var tables = expanded.groups
                if let read {
                    for name in read.groups.keys {
                        if leftOutGroups.contains(name) { continue }
                        let g = read.groups[name]!
                        let writtenName = read.groupWritten[name] ?? name
                        if writtenName.contains(".") { throw LivenError("`group.\"\(writtenName)\"`: a group's name cannot have a dot, which `on` reads as the start of a part") }
                        if g.has("pivot") { throw LivenError("\(g.here("pivot")): a group turns about its origin; `pivot` is for a shape") }
                        try Scene.refuseGroupGlow(g); try g.only(Scene.groupKeys)
                        if let use = tables[name] { throw LivenError("\(use.here("id")): `\(name)` is already a group's name or another shape's `id`") }
                        tables[name] = g
                    }
                } else if let table = try t.table("group") {
                    for name in table.values.keys {
                        if leftOutGroups.contains(name) { continue }
                        let written = try table.require(name, try table.table(name))
                        // A group a movie's shot lifted is read, and refused, at its place in the file.
                        let g = env.shots?.path(ofGroup: name).map { Table(written.values, path: $0, written: written.written) } ?? written
                        if name.contains(".") { throw LivenError("`group.\"\(name)\"`: a group's name cannot have a dot, which `on` reads as the start of a part") }
                        if g.has("pivot") { throw LivenError("\(g.here("pivot")): a group turns about its origin; `pivot` is for a shape") }
                        try Scene.refuseGroupGlow(g); try g.only(Scene.groupKeys)
                        if let use = tables[name] { throw LivenError("\(use.here("id")): `\(name)` is already a group's name or another shape's `id`") }
                        tables[name] = g
                    }
                }
                for name in tables.keys.sorted() {
                    let g = tables[name]!
                    if g.has("pivot") { throw LivenError("\(g.here("pivot")): a group turns about its origin; `pivot` is for a shape") }
                    let on = try acts.readOn(g)
                    let fit = try g.number("fit")
                    if let fit {
                        if on == nil { throw LivenError("\(g.here("fit")) needs `on`: it is the width the group's children were written for, of the part the group is placed on") }
                        if g.has("scale") { throw LivenError("\(g.here("fit")) beside `scale`: `fit` sets the group's scale") }
                        if fit <= 0 { throw LivenError("\(g.here("fit")) must be more than 0") }
                    }
                    // A use on a route stands where its travel puts it, and writes no `at`.
                    let at = on == nil && !g.has("route") ? try g.require("at", try g.numbers("at", count: [2])) : try g.numbers("at", count: [2]) ?? [0, 0]
                    // One number is the group's scale; two scale each axis alone, a negative one flipping it.
                    let scale = try Scene.scale(g, group: true)
                    let skew = try Scene.skew(g) ?? [0, 0]
                    // A copy of a group has the address of the group the file writes.
                    let writtenName = read?.groupWritten[name] ?? name
                    // A cast member drawn alone is the file on show: the use that places it is written nowhere.
                    // A part of a cast member is the cast member file's: written nowhere in the scene, and drawn alone, its own table.
                    let rig = expanded.rigs[name]
                    let address: SceneFile.Address?
                    if expanded.diagramGroups[name] != nil {
                        // A diagram is its entry, and edited there; what its form lays out is written nowhere.
                        address = env.alone != nil ? nil : try SceneFile.Address(parsing: g.path)
                    } else if expanded.diagramParts.contains(name) {
                        address = nil
                    } else if expanded.takes[name] != nil {
                        // A take is its entry, and edited there; what it takes is the referred file's.
                        address = env.alone != nil ? nil : try SceneFile.Address(parsing: g.path)
                    } else if expanded.taken.contains(name) {
                        address = nil
                    } else if expanded.heldGroups.contains(name) {
                        // A held use is its entry in its holder's file, which only the holder drawn alone edits.
                        address = env.alone == nil ? nil : expanded.heldEntries[name]
                    } else if let rig {
                        address = env.alone == nil || expanded.heldGroups.contains(rig.use) ? nil : SceneFile.Address([.key("group"), .key(rig.name)])
                    } else {
                        let lifted = try env.shots?.path(ofGroup: writtenName).map { try SceneFile.Address(parsing: $0) }
                        address = expanded.castMembers[name] == nil ? lifted ?? SceneFile.Address([.key("group"), .key(writtenName)]) : env.alone != nil ? nil : try SceneFile.Address(parsing: g.path)
                    }
                    let fromTake = expanded.takes[name] != nil || expanded.taken.contains(name) || expanded.diagramGroups[name] != nil || expanded.diagramParts.contains(name)
                    let label = expanded.castMembers[name] == nil && rig == nil && !fromTake ? env.shots?.path(ofGroup: writtenName) ?? "group.\(writtenName)" : g.path
                    groupRest.append(Rest(table: g, label: label, kind: "", shape: nil, x: at[0], y: at[1], w: scale.two?[0] ?? scale.one ?? 1, h: scale.two?[1] ?? scale.one ?? 1, tilt: try g.number("tilt", or: 0), parent: nil, on: on, fit: fit, address: address, skewX: skew[0], skewY: skew[1], copy: read?.groupCopies[name] ?? expanded.groupCopies[name]))
                    groupNames.append(name)
                    groupCastMembers.append(expanded.castMembers[name])
                    groupRigs.append(rig)
                    groupLines.append(expanded.lines[name])
                }
            }
            // Each group's place in the list by its name, the first of a name: a shape names its group once, and a movie
            // of many shapes in many groups would otherwise search the list for each.
            groupIndex = Dictionary(groupNames.enumerated().map { ($0.element, $0.offset) }, uniquingKeysWith: { first, _ in first })
            for i in groupRest.indices { groupRest[i].parent = try group(groupRest[i].table) }
            for i in groupRest.indices {
                var chain = [i]
                while let up = groupRest[chain.last!].parent {
                    chain.append(up)
                    if up == i { throw LivenError("`group.\(groupNames[i])` is inside itself (\(chain.map { groupNames[$0] }.joined(separator: " → ")))") }
                    if chain.count > groupRest.count { break }      // a circle further up, reported under its own name
                }
            }

        }

        func settleSets() throws {
            // A set's marks and views: each a point of its member's space, y up and z toward the viewer, carried into
            // the world through its sprite as it rests, by the groups' tables alone, so it is settled before any shape
            // is made. A thing on a mark takes its `at` and `depth` from it in the space of the group it is in; a
            // camera's view gives it where it stands and what it looks at.
            if !acts.setSprites.isEmpty {
                for i in groupRest.indices {
                    try settleMark(i)
                    groupRest[i].table = try marksInMoves(groupRest[i].table, parent: groupRest[i].parent)
                }
                for n in expanded.shapes.indices {
                    let s = expanded.shapes[n]
                    var values = s.values
                    if let v = values["on"] as? String, let dot = v.lastIndex(of: "."), acts.setSprites.contains(String(v[..<dot])) {
                        let on = try acts.readOn(s)!
                        let parent = try group(s)
                        let placed = try into(parent, try mark(on), on.key)
                        let off = try s.numbers("at", count: [2]) ?? [0, 0]
                        values["on"] = nil
                        values["at"] = [placed.x + off[0], placed.y + off[1]]
                        values["depth"] = placed.depth + (try s.number("depth") ?? 0)
                    }
                    let placed = Table(values, path: s.path, written: s.written)
                    expanded.shapes[n] = try marksInMoves(placed, parent: try group(placed))
                }
            }

        }

        func resolveCameras() throws {
            /// The view a camera names, `<sprite>.<view>`, in the world: a shot's own sprite first, by its name there.
            func view(_ written: String, _ key: String, shot k: Int?) throws -> (at: SIMD3<Double>, look: SIMD3<Double>, lens: Double?, roll: Double?, kind: SceneCamera.Kind?) {
                guard let dot = written.lastIndex(of: ".") else {
                    throw LivenError("\(key) is \"\(written)\": a view is named by its sprite and its name, `<sprite>.<view>`")
                }
                let sprite = String(written[..<dot]), name = String(written[written.index(after: dot)...])
                let local = k.flatMap { env.shots?.shots[$0].name }.map { CastMembers.scoped(sprite, in: $0) }
                let (g, set) = try setUse(local.flatMap { acts.setSprites.contains($0) ? $0 : nil } ?? sprite, key)
                guard let v = set.views[name], let at = v.camera.at, let look = v.camera.look else {
                    throw LivenError("\(key) names the view `\(name)`, which `\(sprite)` does not have" + (set.views.isEmpty ? ": its member has no `[view]`" : " (it has: \(set.viewOrder.joined(separator: ", ")))"))
                }
                try atRest(g, key, "names a view of `\(sprite)`")
                func lifted(_ p: SIMD3<Double>) throws -> SIMD3<Double> {
                    let q = try world(p, of: g)
                    return SIMD3(q.x, env.height - q.y, -q.depth)
                }
                return (try lifted(at), try lifted(look), v.camera.lens, v.camera.roll, v.camera.kind)
            }
            func resolveViews(_ track: inout CameraTrack, shot k: Int?) throws {
                if let name = track.written.view {
                    let v = try view(name, "`\(track.written.path).view`", shot: k)
                    track.written.at = track.written.at ?? v.at
                    track.written.look = track.written.look ?? v.look
                    track.written.lens = track.written.lens ?? v.lens
                    track.written.roll = track.written.roll ?? v.roll
                    track.written.kind = track.written.kind ?? v.kind
                }
                for i in track.moves.indices {
                    guard let name = track.moves[i].view else { continue }
                    let path = track.written.listed ? "\(track.written.path).move[\(i)]" : "\(track.written.path).move"
                    let v = try view(name, "`\(path).view`", shot: k)
                    track.moves[i].to = track.moves[i].to ?? v.at
                    track.moves[i].look = track.moves[i].look ?? v.look
                    track.moves[i].lens = track.moves[i].lens ?? v.lens
                    track.moves[i].roll = track.moves[i].roll ?? v.roll
                }
            }
            if let track = movieTrack {
                var resolved = track
                try resolveViews(&resolved, shot: nil)
                movieTrack = resolved
            }
            for k in shotTracks.keys.sorted() {
                var resolved = shotTracks[k]!
                try resolveViews(&resolved, shot: k)
                shotTracks[k] = resolved
            }
            // A go to a view is a move of the camera the frame at its time is seen by.
            var viewGoes = false
            for g in try t.tables("go") where g.has("view") {
                let name = try g.require("view", try g.string("view"))
                guard let at = try acts.time(g, "at") else { throw LivenError("`\(g.path)` gives no `at`: a go says when it starts, seconds or a marker's name") }
                let dur = try g.number("dur", or: motion.move)
                guard dur >= 0, dur.isFinite else { throw LivenError("\(g.here("dur")) is 0 or more: its seconds") }
                let k = env.shots.map { $0.shot(at: at) }
                guard var track = k.map({ shotTracks[$0] }) ?? movieTrack else {
                    throw LivenError("\(g.here("view")): a go to a view moves the camera, and " + (k.map { "the shot `\(env.shots!.shots[$0].name)`" } ?? "the movie") + " states no `[camera]` at \(at) s")
                }
                let v = try view(name, g.here("view"), shot: k)
                var move = CameraMove(at: at - track.start, dur: dur, ease: try acts.ease(g))
                move.to = v.at
                move.look = v.look
                move.lens = v.lens
                move.roll = v.roll
                track.moves.append(move)
                if let k { shotTracks[k] = track } else { movieTrack = track }
                viewGoes = true
            }
            // A camera with a view, or gone to one, is a camera again where its moves end.
            func settled(_ track: inout CameraTrack) throws {
                track.moves = track.moves.enumerated().sorted { ($0.element.at, $0.offset) < ($1.element.at, $1.offset) }.map(\.element)
                for local in [0.0] + track.moves.flatMap({ [$0.at, $0.at + $0.dur] }) {
                    _ = try track.values(at: local, width: env.width, height: env.height, strict: true)
                }
            }
            if !acts.setSprites.isEmpty || viewGoes {
                if var track = movieTrack { try settled(&track); movieTrack = track }
                for k in shotTracks.keys.sorted() { try settled(&shotTracks[k]!) }
            }

        }

        func readDistances() throws {
            // The shapes at rest. A group's name and a shape's `id` are one set of names.
            // Each group's own `distance`, 0 to 1, where it gives one: a far thing is pulled toward its light's sky, so
            // it stands under a light.
            for (i, r) in groupRest.enumerated() {
                guard let d = try r.table.number("distance") else { distances.append(nil); continue }
                guard (0...1).contains(d) else { throw LivenError("\(r.table.here("distance")) is \(d): a distance is 0, near, to 1, the sky itself") }
                guard env.light(ofShot: shot(under: i)) != nil else {
                    throw LivenError("\(r.table.here("distance")): a far thing is pulled toward a scene's sky, and this one stands under none; give the movie, or its shot, a `[light]`")
                }
                distances.append(d)
            }
            // Haze: a set's `[haze]` gives each thing in its sprite's shot, or in a movie with no shots each thing, a
            // distance by how far it rests from the camera's resting eye, worked out once here from the tables. A
            // top-level thing and a thing that stands in depth take their own; a thing under a written `distance` keeps
            // it. A thing's share is what it lacks of the haze above it, so each is pulled by its own distance.
            var shapeHaze: [Int: Double] = [:]
            let hazers = expanded.sets.keys.filter { acts.setSprites.contains($0) && expanded.sets[$0]!.haze != nil && groupIndex[$0] != nil }.sorted()
            if !hazers.isEmpty {
                var asking: [Int?: (name: String, set: SetFile, eye: SIMD3<Double>, scale: Double)] = [:]
                for name in hazers {
                    let g = groupIndex[name]!
                    let k = shot(under: g)
                    let set = expanded.sets[name]!
                    let place = k.map { "the shot `\(env.shots!.shots[$0].name)`" } ?? "the movie"
                    if let other = asking[k] {
                        throw LivenError("`\(set.haze!.path)` of `\(name)` and that of `\(other.name)` both ask for haze in \(place): one set says how far things are, so leave one `[haze]` out")
                    }
                    guard env.light(ofShot: k) != nil else {
                        throw LivenError("`\(set.haze!.path)` of `\(name)` gives far things the sky's tone, and \(place) stands under no light: give the movie, or its shot, a `[light]`")
                    }
                    guard let track = k.map({ shotTracks[$0] }) ?? movieTrack else {
                        throw LivenError("`\(set.haze!.path)` of `\(name)` is measured from where the camera rests, and \(place) states no `[camera]`")
                    }
                    try atRest(g, "`\(set.haze!.path)`", "is measured through `\(name)`")
                    asking[k] = (name, set, track.written.rest(width: env.width, height: env.height).at, scale(try chain(g)))
                }
                let written = distances.indices.map { i -> Bool in
                    var up: Int? = i, steps = 0
                    while let g = up, steps <= groupRest.count { if distances[g] != nil { return true }; up = groupRest[g].parent; steps += 1 }
                    return false
                }
                /// Whether group `i` is a shot's own group.
                func isShot(_ i: Int) -> Bool { groupRest[i].parent == nil && env.shots?.shotIndex(ofGroup: groupNames[i]) != nil }
                /// Whether a thing in `parent` is top-level: in no group, or in its shot's group alone.
                func topLevel(_ parent: Int?) -> Bool { parent.map(isShot) ?? true }
                /// The haze of whatever is in `group`, all its distances together.
                func above(_ group: Int?) -> Double {
                    var near = 1.0, g = group, seen = 0
                    while let i = g, seen <= groupRest.count { near *= 1 - (distances[i] ?? 0); g = groupRest[i].parent; seen += 1 }
                    return 1 - near
                }
                /// The share a thing at `w` takes under the haze asked in its shot, less what is above it.
                func share(_ w: (x: Double, y: Double, depth: Double), _ k: Int?, above h: Double) -> Double? {
                    guard let ask = asking[k] else { return nil }
                    let gap = SIMD3(w.x, env.height - w.y, -w.depth) - ask.eye, d = (gap * gap).sum().squareRoot()
                    let mine = ask.set.hazeShare(at: d, scale: ask.scale)
                    guard mine > h, h < 1 else { return nil }
                    return 1 - (1 - mine) / (1 - h)
                }
                // The groups, each after the groups above it.
                let order = groupRest.indices.sorted { a, b in
                    func depth(_ i: Int) -> Int { var n = 0, up = groupRest[i].parent; while let g = up, n <= groupRest.count { n += 1; up = groupRest[g].parent }; return n }
                    return (depth(a), a) < (depth(b), b)
                }
                for i in order where !written[i] && !isShot(i) {
                    let r = groupRest[i]
                    let deep = try r.table.number("depth") ?? 0
                    guard topLevel(r.parent) || deep != 0 || r.table.has("plane") else { continue }
                    if (try? atRest(r.parent, "", "")) == nil { continue }
                    let m = try chain(r.parent)
                    let depth = try depthOf(r.parent) + deep * scale(m)
                    var w: (x: Double, y: Double, depth: Double)
                    if r.on != nil {
                        // Placed on a shape's part, whose place is known only after: measured on the camera's line of
                        // sight at its depth.
                        guard let ask = asking[shot(under: i)] else { continue }
                        w = (ask.eye.x, env.height - ask.eye.y, depth)
                    } else {
                        let q = CGPoint(x: r.x, y: r.y).applying(m)
                        w = (Double(q.x), Double(q.y), depth)
                    }
                    if let own = share(w, shot(under: i), above: above(r.parent)) { distances[i] = own }
                }
                for n in expanded.shapes.indices {
                    let s = expanded.shapes[n]
                    guard case .success(let parent) = Result(catching: { try group(s) }), !(parent.map { written[$0] } ?? false) else { continue }
                    let own = (try? s.number("depth")).flatMap { $0 } ?? 0
                    guard topLevel(parent) || own != 0 || s.has("plane") else { continue }
                    if (try? atRest(parent, "", "")) == nil { continue }
                    guard let m = try? chain(parent), let base = try? depthOf(parent) else { continue }
                    let depth = base + own * scale(m)
                    var w: (x: Double, y: Double, depth: Double)
                    if s.has("on") {
                        // Placed on a shape's part, whose place is known only after: measured on the camera's line of
                        // sight at its depth.
                        guard let ask = asking[shot(under: parent)] else { continue }
                        w = (ask.eye.x, env.height - ask.eye.y, depth)
                    } else {
                        let at = (try? s.numbers("at", count: [2])).flatMap { $0 } ?? [0, 0]
                        let q = CGPoint(x: at[0], y: at[1]).applying(m)
                        w = (Double(q.x), Double(q.y), depth)
                    }
                    if let h = share(w, shot(under: parent), above: above(parent)) { shapeHaze[n] = h }
                }
            }
            hazeOf = shapeHaze
        }

        func buildShapes() throws {
            var names = Set(groupNames)
            // The keys a shape of each kind takes, made once a kind before the shapes are built across the cores.
            let kindKeys = Dictionary(ShapeKinds.all.map { ($0.name, Set(Scene.shapeKeys + $0.keys + CastMembers.internalShapeKeys)) }, uniquingKeysWith: { a, _ in a })
            /// A shape read from its entry and made, which writes nothing and so runs on any thread: what the serial
            /// pass below places, in entry order.
            struct Built {
                let s: Table
                let kind: ShapeKind
                let wobble: (name: String?, rank: Double?)?
                let parent: Int?
                let light: SceneLight?
                let shadeDepth: Double?
                let pulled: Pull?
                /// Nil for a shape made in the serial pass: see `build`.
                let shape: Shape?
                /// Its resting place, worked out beside its make where the shape was made there; nil where the serial
                /// pass makes it, which then places it.
                let placed: Result<Placed, Error>?
            }
            /// A shape's resting place, worked out from its table and its made shape alone, which writes nothing, so it
            /// runs on any thread beside the make.
            struct Placed {
                let on: On?
                let w: Double, h: Double, tilt: Double
                let skew: [Double]
                let pivot: Pivot?
                let x: Double, y: Double
                /// Thrown after the shape's `id` is checked, where the serial pass works that out.
                let address: Result<SceneFile.Address?, Error>
                let label: String
            }
            func place(_ n: Int, _ s: Table, _ kind: ShapeKind, _ shape: Shape, parent: Int?) throws -> Placed {
                let raw = expanded.shapes[n]
                let on = try acts.readOn(s)
                if parent != nil, s.has("tuck") { throw LivenError("\(s.here("tuck")): a shape in a group cannot `tuck`: a tuck goes to a rect of the frame") }

                // The resting pose. A boolean path has none of its own: its place is its operands', worked out in each
                // frame, so it takes no key that places it and no act that moves it. It may be in a group, whose
                // fade, hide and clip reach it (`framePose`).
                var w: Double, h: Double
                let line = shape as? any TwoEnded
                if (shape as? PathShape)?.op != nil {
                    for key in ["at", "corner", "size", "skew", "pivot", "on", "fly", "move", "tuck", "accent", "physics"] where s.has(key) {
                        throw LivenError("\(s.here(key)): a path built by `op` stands where its operands do, so it takes no `\(key)`; place and move them")
                    }
                    // Its `frame` may fade it and set its depth, which place nothing.
                    if let framed = s.values["frame"] as? [String: Any], let key = framed.keys.sorted().first(where: { !["opacity", "z"].contains($0) }) {
                        throw LivenError("`\(s.path).frame.\(key)`: a path built by `op` stands where its operands do, so its `frame` takes `opacity` and `z` alone; place and move them")
                    }
                    w = 1; h = 1
                } else if shape is Form {
                    // A form stands where its use's joints put it, worked out on the picture in each frame
                    // (`Forms3.swift`): it takes nothing that places it in the frame.
                    if shape is MeshShape { try Scene.checkMesh(s) } else if shape is ReliefShape { try Scene.checkRelief(s) } else if shape is RegionShape { try Scene.checkRegion(s) } else { try Scene.checkForm(s, kind: kind.name) }
                    w = 1; h = 1
                } else if shape is RouteShape {
                    // A route is drawn nowhere, its points in the world or its member's space: nothing places it.
                    for key in ["at", "corner", "size", "tilt", "skew", "pivot", "on", "fly", "move", "frame", "physics", "depth"] where s.has(key) {
                        throw LivenError("\(s.here(key)): a route is drawn nowhere and stands where its `through` points are, so it takes no `\(key)`")
                    }
                    w = 1; h = 1
                } else if let line {
                    // A line and a limb are written by their ends: each stands at their middle, as long as they are
                    // apart, as tall as its stroke or its width and turned their way.
                    for key in ["at", "corner", "size", "tilt"] where s.has(key) {
                        throw LivenError("\(s.here(key)): a \(kind.name) is placed by `from` and `to`, so it takes no `\(key)`")
                    }
                    w = line.length; h = line.thickness
                } else if let one = Table.double(s.values["size"]) {
                    w = one
                    h = one * (shape.aspect ?? 1)
                } else {
                    let wh = try s.require("size", try s.numbers("size", count: [2]))
                    w = wh[0]; h = wh[1]
                }
                let tilt = try line?.angle ?? s.number("tilt", or: 0)
                let skew = try Scene.skew(s) ?? [0, 0]
                let pivot = try Scene.pivot(s)
                var x: Double, y: Double
                if (shape as? PathShape)?.op != nil || shape is Form || shape is RouteShape {
                    x = 0; y = 0
                } else if let line {
                    (x, y) = line.middle
                } else if let c = try s.numbers("corner", count: [2]) {
                    x = c[0] + w / 2; y = c[1] + h / 2
                    // `corner` is the box's top-left at rest; `at` is where its pivot then stands.
                    if let pivot {
                        let (px, py) = pivot.resolve(w: w, h: h)
                        let q = CGPoint(x: px, y: py).applying(Scene.placement(Pose(x: 0, y: 0, w: w, h: h, tilt: tilt, skewX: skew[0], skewY: skew[1]), group: false))
                        x += Double(q.x); y += Double(q.y)
                    }
                } else if on != nil {
                    let c = try s.numbers("at", count: [2]) ?? [0, 0]
                    x = c[0]; y = c[1]
                } else {
                    let c = try s.require("at", try s.numbers("at", count: [2]))
                    x = c[0]; y = c[1]
                }
                // A cast member's shapes are the children of its use's group: the scene file writes the use, not them. Drawn
                // alone, the cast member file is the file, and each has its own entry's address there: in its form's table,
                // for a shape of one of the cast member's smaller forms.
                let address = Result { () throws -> SceneFile.Address? in
                    if expanded.diagramShapes.contains(n) {
                        // A part a diagram's form laid out is written nowhere: its diagram's entry is.
                        return nil
                    } else if !ofCastMember(n, parent: parent) {
                        return try SceneFile.Address(parsing: raw.path)
                    } else {
                        let form = expanded.forms[n].map { [SceneFile.Address.Step.key("form"), .key($0)] } ?? []
                        return env.alone == nil || expanded.takenShapes.contains(n) || expanded.heldShapes.contains(n) ? nil : expanded.indices[n].map { SceneFile.Address(form + [.key("shape"), .index($0)]) }
                    }
                }
                let label = expanded.diagramShapes.contains(n) ? raw.path : "shape[\(n)]"
                return Placed(on: on, w: w, h: h, tilt: tilt, skew: skew, pivot: pivot, x: x, y: y, address: address, label: label)
            }
            func build(_ n: Int) throws -> Built {
                let raw = expanded.shapes[n]
                var s = raw
                if let like = try raw.string("like") {
                    let base = try Templates.resolve(like, in: templates) { LivenError("\(raw.here("like")) names the template `\(like)`, which `[template]` does not have") }
                    s = Table(deepMerge(base, raw.values), path: raw.path)
                }
                let kind = try ShapeKinds.kind(try s.require("kind", try s.string("kind")))
                if s.has("fit") { throw LivenError("\(s.here("fit")): only a group can `fit`; a shape has its `size`") }
                if s.has("clock") { throw LivenError("\(s.here("clock")): a shape takes no `clock`; put it in a group of one, which runs everything inside on the clock") }
                if s.has("scale") {
                    throw LivenError("\(s.here("scale")): a shape is sized by its `size` and scaled by `frame.scale` or its group; a written `scale` is a mark's, flat art laid on a form by `over`")
                }
                try s.only(kindKeys[kind.name] ?? Set(Scene.shapeKeys + kind.keys + CastMembers.internalShapeKeys))
                let wobble = s.has("wobble-seed") || s.has("wobble-rank") ? (name: try s.string("wobble-seed"), rank: try s.number("wobble-rank")) : nil
                // Its group, and so its shot and its light, before it is made: what is made under a light reads it.
                let parent = try group(s)
                let light = env.light(ofShot: shot(under: parent))
                var shadeDepth: Double?
                // A lit mesh paints in its material's `color` and `opacity` where it writes neither, before its ramps
                // and its shade are worked out from its color.
                if kind.name == "mesh" { s = try Scene.litMaterialLook(s, madeOf: madeOf(s, parent: parent), real: try realOf(s, parent: parent), style: env.style) }
                // A mesh's tones past its shade, its pattern's tones and its shine, worked out in the style as written
                // under its light, as its shade is below, before the shade is filled in.
                if kind.name == "mesh" {
                    let lit = light ?? SceneLight.panel(style: env.style)
                    s = try MeshShape.ramps(s, amount: lit.amount, strength: lit.shine, style: env.style)
                }
                // A lit limb's shade side is its color's shade at the light's amount where it names none, worked out
                // here because a shape is made from its table alone. A mesh is always lit in two tones.
                if ["limb", "ball", "block"].contains(kind.name) && s.has("lit") || kind.name == "mesh", !s.has("shade"), s.values["fill"] as? Bool != false {
                    let color = s.values["color"] == nil ? "blue" : s.values["color"] as? String
                    if let color, env.style.gradients[color] == nil {
                        let amount = (light ?? SceneLight.panel(style: env.style)).amount
                        var values = s.values
                        values["shade"] = try Shade.of(color, depth: amount, style: env.style)
                        s = Table(values, path: s.path, written: s.written)
                        shadeDepth = amount
                    }
                }
                // A cast shade is its receiver's color's shade at the light's amount where it gives no color of its own.
                if kind.name == "path", s.has("cast"), !s.has("color"), let onto = try s.string("onto") {
                    guard let receiver = expanded.shapes.first(where: { $0.values["id"] as? String == onto }) else {
                        throw LivenError("\(s.here("onto")) names `\(onto)`, which no shape's `id` is")
                    }
                    var written = receiver.values
                    if let like = try receiver.string("like"), let base = try? Templates.resolve(like, in: templates, missing: { LivenError("") }) {
                        written = deepMerge(base, receiver.values)
                    }
                    guard let color = written["color"] as? String, env.style.gradients[color] == nil else {
                        throw LivenError("\(s.here("onto")) names `\(onto)`, which is painted " + (written["color"] == nil ? "in no written `color`" : "in a gradient") + ": its cast shade takes its color from the receiver's flat `color`, or gives its own")
                    }
                    let amount = (light ?? SceneLight.panel(style: env.style)).amount
                    var values = s.values
                    values["color"] = try Shade.of(color, depth: amount, style: env.style)
                    s = Table(values, path: s.path, written: s.written)
                }
                // A plane turned from its light takes its color's dimmer tone, half a tone at the light's amount, worked
                // out in the style as written before a pull.
                if let facing = try Scene.faces(s) {
                    guard let color = s.values["color"] as? String, env.style.gradients[color] == nil else {
                        throw LivenError("\(s.here("faces")): a plane takes the lit or the dimmer tone of its own flat `color`, and this one is painted " + (s.values["color"] == nil ? "in no written `color`" : "in a gradient"))
                    }
                    let lit = light ?? SceneLight.panel(style: env.style)
                    if (facing * lit.from).sum() < 0 {
                        var values = s.values
                        values["color"] = try Shade.of(color, depth: 0.5 * lit.amount, style: env.style)
                        s = Table(values, path: s.path, written: s.written)
                    }
                }
                // A far shape is made in its pulled style, so every color it resolves, its defaults too, is pulled.
                let pulled = pull(in: parent, light: light, own: hazeOf[n] ?? 0)
                // That swaps the `Env`'s look, and a crop notes in the `Env` the cells the bindings lack, so those two
                // are made in the serial pass; every other kind reads the `Env` and writes nothing.
                let shape = pulled == nil && kind.name != "crop" ? try kind.make(s, env) : nil
                let placed = shape.map { made in Result { try place(n, s, kind, made, parent: parent) } }
                return Built(s: s, kind: kind, wobble: wobble, parent: parent, light: light, shadeDepth: shadeDepth, pulled: pulled, shape: shape, placed: placed)
            }
            // Every lazy of the `Env` a shape's make reads, made on this thread before the split.
            _ = env.fontCatalog
            let workers = Cores.workers
            let lofted = expanded.shapes.count < Scene.buildFloor
                && expanded.shapes.lazy.filter { ($0.values["kind"] as? String) == "mesh" }.prefix(Scene.meshBuildFloor).count >= Scene.meshBuildFloor
            let split = workers > 1 && (expanded.shapes.count >= Scene.buildFloor || lofted || Cores.ignoresFloors) ? workers : 1
            let built = Cores.each(expanded.shapes.count, workers: split) { n in Result { try build(n) } }
            // The serial pass, in entry order: a shape's build refusal is thrown at its own place, before its own checks
            // and after every earlier shape's, so the first refusal and the sources' order are one thread's.
            for n in expanded.shapes.indices {
                let b = try built[n].get()
                let s = b.s, kind = b.kind, parent = b.parent, light = b.light, pulled = b.pulled
                if let wobble = b.wobble { wobbleGiven[n] = wobble }
                if let depth = b.shadeDepth { shadeDepths[n] = depth }
                let shape = try b.shape ?? reading(pulled) { try kind.make(s, env) }
                if let picture = shape as? LivenKit.Picture { env.sources.append(picture.url) }
                let p = try (b.placed ?? Result { try place(n, s, kind, shape, parent: parent) }).get()
                if let id = try s.string("id") {
                    if id.contains(".") { throw LivenError("\(s.here("id")) cannot have a dot, which `on` reads as the start of a part") }
                    if names.contains(id) { throw LivenError("\(s.here("id")): `\(id)` is already a group's name or another shape's `id`") }
                    names.insert(id)
                    ids[id] = n
                }
                let address = try p.address.get()
                shapeRest.append(Rest(table: s, label: p.label, kind: kind.name, shape: shape, x: p.x, y: p.y, w: p.w, h: p.h, tilt: p.tilt, parent: parent, on: p.on, fit: nil, address: address, skewX: p.skew[0], skewY: p.skew[1], pivot: p.pivot, copy: expanded.copies[n], light: light, pull: pulled))
            }

        }

        func settleAnchors() throws {
            // The anchors: each resolved once, at rest, on first need, so a target may come later in the file and may
            // itself be placed on another. `busy` is what is being placed now, which is how a circle is seen.
            var settled: Set<String> = [], busy: Set<String> = []
            func turned(_ x: Double, _ y: Double, by tilt: Double) -> (Double, Double) {
                let r = tilt * .pi / 180
                return (x * cos(r) - y * sin(r), x * sin(r) + y * cos(r))
            }
            /// The center of a part of a shape as the shape stands at rest, in the frame, and the part's width there.
            func anchor(_ on: On) throws -> (x: Double, y: Double, width: Double) {
                guard let n = ids[on.id] else {
                    throw LivenError("\(on.key) names `\(on.id)`, which no shape's `id` is (there are: \(ids.keys.sorted().joined(separator: ", ")))" + leftOutNote(on.id))
                }
                try settleShape(n)
                let target = shapeRest[n]
                var parts = target.shape?.parts(w: target.w, h: target.h) ?? [:]
                parts["box"] = CGRect(x: -target.w / 2, y: -target.h / 2, width: target.w, height: target.h)
                guard let part = parts[on.part] else {
                    throw LivenError("\(on.key): a `\(target.kind)` has no part `\(on.part)` (it has: \(parts.keys.sorted().joined(separator: ", ")))")
                }
                var x = Double(part.midX), y = Double(part.midY), width = Double(part.width)
                // Off one scale and one turn at any step, through the whole placement of each, the target's pivot and
                // skew and each group's uneven scale or skew included; the part's width is what the matrix makes of it.
                var chain: [Int] = [], above = target.parent
                while let i = above, chain.count <= groupRest.count { chain.append(i); above = groupRest[i].parent }
                for i in chain { try settleGroup(i) }
                let similar = chain.allSatisfy { groupRest[$0].w == groupRest[$0].h && groupRest[$0].w >= 0 && groupRest[$0].skewX == 0 && groupRest[$0].skewY == 0 }
                if target.pivot != nil || target.skewX != 0 || target.skewY != 0 || !similar {
                    let (px, py) = target.pivot?.resolve(w: target.w, h: target.h) ?? (0, 0)
                    var m = Scene.placement(Pose(x: target.x, y: target.y, w: target.w, h: target.h, tilt: target.tilt, skewX: target.skewX, skewY: target.skewY, px: px, py: py), group: false)
                    for i in chain {
                        let g = groupRest[i]
                        m = m.concatenating(Scene.placement(Pose(x: g.x, y: g.y, w: g.w, h: g.h, tilt: g.tilt, skewX: g.skewX, skewY: g.skewY), group: true))
                    }
                    let q = CGPoint(x: x, y: y).applying(m)
                    return (Double(q.x), Double(q.y), width * hypot(Double(m.a), Double(m.b)))
                }
                if target.tilt != 0 { (x, y) = turned(x, y, by: target.tilt) }
                x = target.x + x
                y = target.y + y
                // Up through the groups the target is in, as each stands at rest: the mapping a child's pose takes.
                var up = target.parent
                while let i = up {
                    try settleGroup(i)
                    let g = groupRest[i]
                    if g.tilt == 0 && g.w == 1 {
                        x = g.x + x
                        y = g.y + y
                    } else if g.tilt == 0 {
                        x = g.x + g.w * x
                        y = g.y + g.w * y
                    } else {
                        (x, y) = turned(x, y, by: g.tilt)
                        x = g.x + g.w * x
                        y = g.y + g.w * y
                    }
                    width *= g.w
                    up = g.parent
                }
                return (x, y, width)
            }
            func settleGroup(_ i: Int) throws {
                let key = "group \(i)"
                if settled.contains(key) { return }
                if let on = groupRest[i].on {
                    if busy.contains(key) { throw LivenError("`\(groupRest[i].label)` is placed on `\(on.id)`, which is inside it") }
                    busy.insert(key)
                    let a = try anchor(on)
                    groupRest[i].x = a.x + groupRest[i].x
                    groupRest[i].y = a.y + groupRest[i].y
                    if let fit = groupRest[i].fit {
                        groupRest[i].w = a.width / fit
                        groupRest[i].h = a.width / fit
                    }
                    busy.remove(key)
                }
                settled.insert(key)
            }
            func settleShape(_ n: Int) throws {
                let key = "shape \(n)"
                if settled.contains(key) { return }
                if let on = shapeRest[n].on {
                    if busy.contains(key) { throw LivenError("\(on.key): `\(on.id)` is itself placed on this shape") }
                    busy.insert(key)
                    let a = try anchor(on)
                    shapeRest[n].x = a.x + shapeRest[n].x
                    shapeRest[n].y = a.y + shapeRest[n].y
                    busy.remove(key)
                }
                settled.insert(key)
            }
            for i in groupRest.indices { try settleGroup(i) }
            for n in shapeRest.indices { try settleShape(n) }

        }

        func readLookups() throws {




            /// The shapes some `trace` names, whose `draw` needs no stroke.
            for r in shapeRest + groupRest {
                if let name = try r.table.string("trace"), let n = ids[name] { traced.insert(n) }
            }


            // Each route in the world, by its name: a movie's points as written, carried by the movie's groups above it as
            // a frame point is (a shot's group at the frame's corner leaves them where they are), and a cast member's
            // carried through its use at rest as a set's marks are, written in its own space with y up about its middle;
            // its radius by the same scale.
            for (id, n) in ids {
                guard let rs = shapeRest[n].shape as? RouteShape else { continue }
                var points = rs.through, radius = rs.radius
                if let g = shapeRest[n].parent {
                    let m = try chain(g), deep = try depthOf(g)
                    let members = expanded.indices[n] != nil || groupCastMembers[g] != nil
                    points = try points.map { p in
                        if members {
                            let q = try world(SIMD3(p.x, p.y, p.z), of: g)
                            return Point3(q.x, env.height - q.y, -q.depth)
                        }
                        let q = CGPoint(x: p.x, y: env.height - p.y).applying(m)
                        return Point3(Double(q.x), env.height - Double(q.y), p.z * scale(m) - deep)
                    }
                    radius *= scale(m)
                }
                if let route = Route(through: points, radius: radius) { routeWorlds[id] = route; routeShapeIndex[id] = n }
            }

            // Each group's own `jaunt`, and the jaunt a thing under `parent` takes where it sets none: the nearest
            // group's above it, else the movie's or its style's.
            groupJaunts = try groupRest.map { try Jaunt.read($0.table) }
            // Each group's own `material`, and the weight a thing under `parent` takes where it names none: the nearest
            // group's material's above it, else no material's. A `mass` the thing's own `physics` writes comes first, as
            // `material('weight')` reads it in a frame (`Scene.writtenNumber`), so `trip_time` gives one answer in both.
            groupMaterials = try groupRest.map { try Scene.readMaterial($0.table, env.style) }
            jauntsUp = nearestUp(groupJaunts)
            materialsUp = nearestUp(groupMaterials)
        }

        func readGroupActs() throws {
            // The acts, from where each now stands.
            // A thing the file writes once is noted once, however many copies its `each`, or a group's, makes of it.
            for (i, r) in groupRest.enumerated() {
                acts.timeShot = shot(under: i)
                for key in ["enter", "leave"] where try acts.drawUse(r.table, key) {
                    throw LivenError("\(r.table.here(key)): a group draws nothing, so it has no stroke to draw; give the move to a shape in it")
                }
                acts.actJaunt = try Jaunt.read(r.table) ?? inheritedJaunt(r.parent)
                acts.actMaterial = made(groupMaterials[i], under: r.parent, in: r.table)
                groups.append(Actor(
                    name: groupNames[i], shape: nil, x: r.x, y: r.y, w: r.w, h: r.h, tilt: r.tilt, index: 0, shadow: false,
                    enter: try acts.readEnter(r.table, x: r.x, y: r.y, group: true, base: r.address), moves: try acts.readMoves(r.table, x: r.x, y: r.y, aspect: nil, group: true, base: r.address, track: track), accents: try acts.readAccents(r.table, group: true, base: r.address), tuck: nil, exit: try acts.readExit(r.table, group: true, base: r.address), parent: r.parent, clip: try clipShape(r.table, own: nil), trace: try traceShape(r.table, own: nil), blink: try acts.readBlink(r.table), castMember: groupCastMembers[i], address: r.address,
                    hide: try r.table.bool("hide"), lock: try r.table.bool("lock"), wobble: try r.table.bool("wobble", or: true), opacity: try Scene.opacity(r.table) ?? 1, skewX: r.skewX, skewY: r.skewY, copy: r.copy, frame: try Scene.readFrame(r.table, group: true), physics: try Scene.readPhysics(r.table, copy: r.copy, time: acts.time), echo: try Scene.readEcho(r.table), clock: try Clock.read(r.table, path: r.label, time: acts.time)))
                groups[groups.count - 1].lines = groupLines[i]
                groups[groups.count - 1].material = try Scene.readMaterial(r.table, env.style)
                groups[groups.count - 1].jaunt = try Jaunt.read(r.table)
                groups[groups.count - 1].real = try Real.read(r.table)
                groups[groups.count - 1].mm = try Scene.readMillimeters(r.table)
                groups[groups.count - 1].light = env.light(ofShot: acts.timeShot)
                groups[groups.count - 1].pull = pull(in: i, light: groups[groups.count - 1].light)
                if let f = try floorShape(r.table, own: nil, light: groups[groups.count - 1].light) { groups[groups.count - 1].floor = f.shape; groups[groups.count - 1].contactInk = f.ink; groups[groups.count - 1].patchInk = f.patch }
                groups[groups.count - 1].rig = groupRigs[i]
                groups[groups.count - 1].z = try r.table.number("z")
                (groups[groups.count - 1].depth, groups[groups.count - 1].plane, groups[groups.count - 1].stand) = try Scene.readStanding(r.table)
                // A part or a use of a member in depth turns in depth; every other group is flat, and turns by `tilt`.
                let depthPart = groupRigs[i].map { !$0.isSlot && expanded.skeletons[$0.use] != nil } ?? false
                let depthUse = expanded.skeletons[groupNames[i]] != nil
                groups[groups.count - 1].depthPart = depthPart
                groups[groups.count - 1].inDepthUse = depthUse
                // A use of a member in depth may ride a route: it stands on the route at its `travel` and heads along it.
                let framedTravel = (r.table.values["frame"] as? [String: Any])?["travel"] != nil
                let movedTravel = try r.table.tables("move").contains { $0.has("travel") }
                if let name = try r.table.string("route") {
                    guard depthUse else {
                        throw LivenError("\(r.table.here("route")): a use of a member in depth rides a route, one whose parts' joints are three numbers; this group is not one")
                    }
                    guard let route = routeWorlds[name] else {
                        let routeNames = routeWorlds.keys.sorted()
                        throw LivenError("\(r.table.here("route")) names `\(name)`, which is no route's `id`" + (routeNames.isEmpty ? ": a route is a shape of `kind = \"route\"`" : " (there are: \(routeNames.joined(separator: ", ")))"))
                    }
                    for k in ["at", "depth"] where r.table.has(k) {
                        throw LivenError("\(r.table.here(k)) beside `route`: a use on a route stands where its `travel` puts it")
                    }
                    let ahead = try r.table.number("ahead") ?? 0, travel = try r.table.number("travel") ?? 0
                    guard ahead.isFinite, travel.isFinite else {
                        throw LivenError("\(r.table.here(ahead.isFinite ? "travel" : "ahead")) is a distance along the route, px")
                    }
                    groups[groups.count - 1].route = RouteRide(name: name, route: route, ahead: ahead)
                    groups[groups.count - 1].travel = travel
                } else if let k = ["travel", "ahead"].first(where: { k in r.table.values[k].map { k != "travel" || Table.double($0) != nil } ?? false }) ?? (framedTravel ? "frame.travel" : movedTravel ? "move.travel" : nil) {
                    throw LivenError("\(r.table.here(k)) is how a use rides a route: give it `route`, a route's `id`")
                }
                if let turn = try Scene.readTurn(r.table) { groups[groups.count - 1].turn = turn }
                if !depthPart, !depthUse {
                    let framed = (r.table.values["frame"] as? [String: Any])?["turn"] != nil
                    let moved = try r.table.tables("move").contains { $0.has("turn") }
                    if r.table.has("turn") || framed || moved {
                        let key = r.table.has("turn") ? "turn" : framed ? "frame.turn" : "move.turn"
                        throw LivenError("\(r.table.here(key)) turns a part or a use of a member in depth, whose parts' joints are three numbers; this group is flat, and turns by `tilt`")
                    }
                }
                // A part is the cast member file's to name.
                if groupRigs[i] != nil { continue }
                // A cast member's use with no `id` is named for its cast member and its count, `phone#1`; drawn alone it is written nowhere.
                guard r.address != nil else { continue }
                guard first(r) else { continue }
                let name = read?.groupWritten[groupNames[i]] ?? groupNames[i]
                if let castMember = groupCastMembers[i], name.hasPrefix(castMember + "#"), name.dropFirst(castMember.count + 1).allSatisfy(\.isNumber) {
                    if Scene.acts(groups[i]) { namingNotes.append("\(r.label), a use of the cast member `\(castMember)` with acts, has no `id`") }
                } else if short(name) {
                    namingNotes.append("`\(name)` (\(r.label)) is too short to say what it is")
                }
            }
            // An `appear` or an `exit` with `parts` on a sprite is its rig's: each part gets the act for itself, a beat
            // from the part it is in. A part made of something that gives lands past its size and comes back, by its own
            // material and `jaunt`, as a go with `settle` ends it.
            Scene.byParts(&groups, rigs: groupRigs) { j, base in
                let m = made(groupMaterials[j], under: groupRest[j].parent, in: groupRest[j].table)
                return Settle.curve(base: base, give: m.give, ring: m.ring, jaunt: groupJaunts[j] ?? inheritedJaunt(groupRest[j].parent))
            }
        }

        func readShapeActs() throws {
            // The look every shape's own material is read in, outside a far thing's pulled style, read once: a `Style`
            // copied out of the `Env` at each read retains every table it holds.
            let style = env.style
            actors.reserveCapacity(actors.count + shapeRest.count)
            for (n, r) in shapeRest.enumerated() {
                let s = r.table
                guard let shape = r.shape else { continue }
                acts.timeShot = shot(under: r.parent)
                let ownJaunt = try Jaunt.read(s)
                acts.actJaunt = ownJaunt ?? inheritedJaunt(r.parent)
                let ownMaterial = try Scene.readMaterial(s, style)
                acts.actMaterial = made(ownMaterial, under: r.parent, in: s)
                let enter = try acts.readEnter(s, x: r.x, y: r.y, group: false, base: r.address)
                if (shape as? PathShape)?.op != nil, case .fly = enter {
                    throw LivenError("\(s.here("enter")): a path built by `op` stands where its operands do, so it does not fly in; `appear` fades it in")
                }
                let moves = try reading(r.pull) { try acts.readMoves(s, x: r.x, y: r.y, aspect: shape.aspect, group: false, base: r.address, path: shape as? PathShape, shape: shape, kind: r.kind, track: track) }
                let accents = try reading(r.pull) { try acts.readAccents(s, group: false, base: r.address, shape: shape, kind: r.kind) }
                var tuck: Tuck?
                if let k = try s.table("tuck") {
                    try k.only(["cell", "at", "stagger", "dur", "fit", "light", "ease"])
                    let fit = try k.string("fit") ?? (shape.aspect == nil ? "rect" : "width")
                    guard ["rect", "width", "box"].contains(fit) else { throw LivenError("\(k.here("fit")) is one of rect, width, box") }
                    guard let at = try acts.time(k, "at") ?? acts.beats["snap"] else { throw LivenError("\(k.path) needs `at`, or a beat named `snap`") }
                    tuck = Tuck(
                        at: at, stagger: try k.number("stagger", or: 0), dur: try k.number("dur", or: motion.tuck),
                        cell: try env.rect(k.values["cell"], in: \.cells, what: "\(k.path): `cell`"), fit: fit, light: try k.bool("light"), ease: try acts.ease(k))
                }

                let exit = try acts.readExit(s, group: false, base: r.address)

                // The actor is made and finished here and appended once: each read of `actors[actors.count - 1]`
                // copied the whole of it.
                var a = Actor(
                    name: "\(r.kind) \(n + 1)", shape: shape, x: r.x, y: r.y, w: r.w, h: r.h, tilt: r.tilt,
                    index: try s.number("index", or: Double(n)), shadow: try s.bool("shadow", or: true),
                    enter: enter, moves: moves, accents: accents, draws: try acts.readDraws(s, shape: shape, kind: r.kind, base: r.address, traced: traced.contains(n)), tuck: tuck, exit: exit, parent: r.parent, clip: try clipShape(s, own: n), trace: try traceShape(s, own: n), operands: try operands(s, shape, own: n), blink: try acts.readBlink(s), type: try acts.readType(s, characters: shape.characters), address: r.address, kind: r.kind,
                    hide: try s.bool("hide"), lock: try s.bool("lock"), wobble: try s.bool("wobble", or: true), opacity: try Scene.opacity(s) ?? 1, skewX: r.skewX, skewY: r.skewY, pivot: r.pivot, copy: r.copy, frame: try Scene.readFrame(s, group: false, kind: r.kind), physics: try Scene.readPhysics(s, copy: r.copy, time: acts.time), echo: try Scene.readEcho(s))
                try Scene.checkFramedText(a, s)
                try Scene.checkFramedEnds(a, s)
                try Scene.checkFramedThrough(a, s)
                a.ofCastMember = ofCastMember(n, parent: r.parent)
                a.material = ownMaterial
                a.jaunt = ownJaunt
                a.real = try Real.read(s)
                // Under a scene's light the style's shadow is off, a label's too: the light draws its own shadows.
                a.light = r.light
                a.pull = r.pull
                // A glow's color is read as the thing's own colors are, pulled toward the sky where it stands far.
                if s.values["glow"] != nil { a.glow = try reading(r.pull) { try Scene.readGlow(s, env.style) } }
                try Scene.checkFramedGlow(a, s)
                if r.light != nil { a.shadow = false }
                a.shadeDepth = shadeDepths[n]
                if let f = try floorShape(s, own: n, light: r.light) { a.floor = f.shape; a.contactInk = f.ink; a.patchInk = f.patch }
                if let name = try s.string("lamp") {
                    guard let light = r.light else {
                        throw LivenError("\(s.here("lamp")): a lamp is a scene's light's, and this plane stands under none; give the movie, or its shot, a `[light]` with a `[[light.lamp]]`")
                    }
                    guard let lamp = light.lamps.first(where: { $0.id == name }) else {
                        throw LivenError("\(s.here("lamp")) names `\(name)`, which no lamp of its light is" + (light.lamps.isEmpty ? " (it has none)" : " (it has: \(light.lamps.map(\.id).joined(separator: ", ")))"))
                    }
                    guard shape is Outlined else { throw LivenError("\(s.here("lamp")): a `\(r.kind)` has no outline for a lamp to tint") }
                    a.lamp = lamp
                    if let glass = lamp.glass {
                        // A plane in a shot names its glass as the shot's things are named, `<shot>/<name>`, which a
                        // shot's own light writes as the bare name; the movie's names are tried after.
                        let shotName = acts.timeShot.flatMap { env.shots?.shots[$0].name }
                        let names = (shotName.map { [CastMembers.scoped(glass, in: $0)] } ?? []) + [glass]
                        if let k = names.lazy.compactMap({ self.ids[$0] }).first { a.glass = .shape(k) }
                        else if let k = names.lazy.compactMap({ self.groupNames.firstIndex(of: $0) }).first { a.glass = .group(k) }
                        else { throw LivenError("the lamp `\(lamp.id)`'s `glass` names `\(glass)`, which no shape's `id` or group's name is" + leftOutNote(glass)) }
                    }
                }
                a.isLabel = s.has("label-of")
                a.z = try s.number("z")
                (a.depth, a.plane, a.stand) = try Scene.readStanding(s)
                a.rank = expanded.ranks.isEmpty ? n : expanded.ranks[n]
                // A cast member's shapes are the cast member file's to name, and take no `id` in the scene.
                if r.address != nil, !a.ofCastMember, first(r) {
                    if let id = try s.string("id") {
                        if short(id) { namingNotes.append("`\(id)` (\(r.label)) is too short to say what it is") }
                    } else if Scene.acts(a) {
                        namingNotes.append("\(r.label), a \(r.kind) with acts, has no `id`")
                    }
                }
                actors.append(a)
            }
            // One actor a shape, in order: the ranks copied across stand beside the shapes they were made for.
            assert(actors.count == expanded.shapes.count)
        }

        func readStates() throws {
            // A scene with no shapes yet is its ground alone, which is where a new one in the app starts.
            // The states' gos become moves of the things they change, among each thing's own by start; only then is
            // each morph paired with the outline before it and each change of paint with the paint before it.
            // A state and a go are the scene's, on the scene's time.
            acts.timeShot = nil
            // A go that settles reads what each part is made of and its jaunt, so both are resolved before the gos are read.
            Scene.resolveMaterials(groups: &groups, actors: &actors)
            Scene.resolveJaunts(groups: &groups, actors: &actors, movie: writtenJaunt ?? env.style.motion.jaunt)
            let style = env.style
            stateReading = StateReading(time: acts.time, ease: acts.ease, paint: { [acts] in try acts.readPaint($0, shape: $1, kind: $2, accent: false) }, dur: motion.move,
                                       material: { style.material($0) })
            states = try Scene.readStates(t, groups: &groups, actors: &actors, groupNames: groupNames, ids: ids,
                                              groupOrigins: try groupRest.map(origin), shapeOrigins: try shapeRest.map(origin), poses: expanded.poses, faces: expanded.faces, heads: expanded.heads, sprites: expanded.castMembers, expressions: env.expressions,
                                              liveParams: expanded.liveParams, stateReading)
            try Scene.checkThroughMoves(actors)
            try Scene.pairOutlines(&actors)
            try Scene.checkPaint(actors, tables: { shapeRest[$0].table.path })

        }

        func checkActs() throws {
            // A track is followed where it is drawn, so it may not itself be finding its place from a track: neither the
            // shape nor any group it is in travels along a named shape. That also keeps a thing off a track inside it.
            func follows(_ a: Actor) -> Bool { a.moves.contains { if case .shape = $0.along { return true } else { return false } } }
            // Read through the arrays, so a thing that follows no track is never copied whole.
            func moves(_ n: Int) -> [Move] { n < groups.count ? groups[n].moves : actors[n - groups.count].moves }
            for k in 0 ..< groups.count + actors.count where moves(k).contains(where: { $0.along != nil }) {
                for m in moves(k) {
                    guard case .shape(let n, _, let key, let name)? = m.along else { continue }
                    var up: Actor? = actors[n]
                    while let b = up {
                        if follows(b) {
                            throw LivenError("\(key) names `\(name)`, which travels along a shape itself, or is in a group that does: a track follows no track")
                        }
                        up = b.parent.map { groups[$0] }
                    }
                }
            }

            // A boolean path is built from its operands, so none of them may be built, however far down, from it.
            for n in actors.indices where !actors[n].operands.isEmpty {
                let a = actors[n]
                var seen: Set<Int> = [], next = a.operands
                while let m = next.popLast() {
                    if m == n {
                        throw LivenError("`\(a.address.map { "\($0)" } ?? a.name).of` is built, through another path built by `op`, from itself")
                    }
                    if seen.insert(m).inserted { next += actors[m].operands }
                }
            }

            // A move's carriage works from its act's start until its settle is over, now that the acts are read.
            Scene.holdCarriage(groups: &groups, actors: &actors)
            // What physics reads of other things: a simulated thing in no simulated group, and each spring's `to`.
            try Scene.checkPhysics(groups: &groups, actors: &actors, groupLabels: groupRest.map(\.label), shapeLabels: shapeRest.map(\.table.path), ids: ids, groupNames: groupNames)
            // Each clock's default span, and which things run on a clock and how fast.
            try Clock.resolve(groups: &groups, actors: &actors, groupLabels: groupRest.map(\.label), shapeLabels: shapeRest.map(\.table.path))

        }

        func finishActs() throws {
            // The params a picture's one go eases, which stand in for the movie's gos'.
            var pictureParams: [String: [String: [ParamTrack.Go]]] = [:]
            // A picture: the scene as it stands in one state, drawn by a go to it that has finished by 0, every act
            // the file writes cleared, so the made moves reach their targets exactly.
            if let picture {
                // A cast member drawn alone is drawn in one of its poses, gone to by its one use; a scene, in one of its states.
                let alone = env.alone == nil ? nil : expanded.poses.first
                if env.alone != nil {
                    guard picture == "rest" || alone?.poses[picture] != nil else {
                        throw LivenError("no pose `\(picture)` to draw (there are: \(alone?.known ?? "rest"))")
                    }
                } else {
                    let names = (try t.table("state"))?.values.keys.sorted() ?? []
                    guard picture == "rest" || names.contains(picture) else {
                        throw LivenError("no state `\(picture)` to draw (there are: \((names + ["rest"]).joined(separator: ", ")))")
                    }
                }
                func clear(_ a: inout Actor) {
                    a.enter = .still
                    a.moves = []; a.accents = []; a.draws = []
                    a.tuck = nil; a.exit = nil; a.blink = nil; a.type = nil
                }
                for i in groups.indices { clear(&groups[i]) }
                for n in actors.indices { clear(&actors[n]) }
                // A picture is one frame at rest in a state: a clock would shift the made move away from it.
                for i in groups.indices { groups[i].clock = nil; groups[i].underClock = false; groups[i].pace = 1 }
                for n in actors.indices { actors[n].underClock = false; actors[n].pace = 1 }
                var values = t.values
                var go: [String: Any] = ["to": picture, "at": -1.0, "dur": 1.0]
                if let alone { go["use"] = alone.use }
                values["go"] = [go]
                pictureParams = try Scene.readStates(Table(values, path: ""), groups: &groups, actors: &actors, groupNames: groupNames, ids: ids,
                                                     groupOrigins: try groupRest.map(origin), shapeOrigins: try shapeRest.map(origin), poses: expanded.poses, faces: expanded.faces, heads: expanded.heads, sprites: expanded.castMembers, expressions: env.expressions,
                                                     liveParams: expanded.liveParams, stateReading).paramGos
                try Scene.pairOutlines(&actors)
                goes = []
            } else {
                goes = states.goes
            }
            // The simulated things, each told its index. A picture is one frame in a state, and simulates nothing.
            Scene.resolveMaterials(groups: &groups, actors: &actors)
            Scene.resolveJaunts(groups: &groups, actors: &actors, movie: writtenJaunt ?? env.style.motion.jaunt)
            Scene.resolveReals(groups: &groups, actors: &actors, movie: try Real.read(t) ?? env.style.real)
            Scene.resolveMillimeters(groups: &groups, actors: &actors)
            Scene.foldMaterials(groups: &groups, actors: &actors, style: env.style)
            try Scene.checkMaterialLook(actors, style: env.style)
            simulation = picture == nil ? Simulation.make(actors: &actors, groups: &groups, settings: settings) : nil
            // Each read worked out before the write, so the thing is borrowed rather than copied for the read.
            for n in actors.indices { let rests = Scene.restsThroughout(actors[n]); actors[n].target = .shape(n); actors[n].rests = rests }
            for i in groups.indices { let rests = Scene.restsThroughout(groups[i]); groups[i].target = .group(i); groups[i].rests = rests }
            // Each use's params that move in time, by its group's index, and for every thing in a use the nearest
            // such use above it, whose params its formulas read.
            if !expanded.liveParams.isEmpty {
                var index: [String: Int] = [:]
                for (i, name) in groupNames.enumerated() where index[name] == nil { index[name] = i }
                for (name, live) in expanded.liveParams {
                    guard let i = index[name] else { continue }
                    // A picture is one frame at rest in a state, eased there by its one go and by none of the movie's.
                    let gos = (picture == nil ? states.paramGos : pictureParams)[name] ?? [:]
                    tracks[i] = live.reduce(into: [:]) { out, p in out[p.key] = ParamTrack(p.value, gos: gos[p.key] ?? []) }
                }
                func nearest(_ start: Int?) -> Int? {
                    var up = start, seen = 0
                    while let i = up, seen <= groups.count {
                        if tracks[i] != nil { return i }
                        up = groups[i].parent
                        seen += 1
                    }
                    return nil
                }
                for i in groups.indices { groups[i].paramUse = nearest(i) }
                for n in actors.indices { actors[n].paramUse = nearest(actors[n].parent) }
            }
            // Each formula of a thing that does not rest is given its routine in its program's flat form, once, here: a
            // resting thing works each formula out once, which the tree does as well.
            if compiles {
                let resting = BingoCompiling.isForced
                func link(_ a: inout Actor) {
                    guard !a.frame.isEmpty, resting || !a.rests else { return }
                    for (key, chain) in a.frame {
                        var linked = chain
                        for k in linked.indices { linked[k].flat = Bingo.Compiled.link(for: linked[k]) }
                        a.frame[key] = linked
                    }
                }
                for n in actors.indices { link(&actors[n]) }
                for i in groups.indices { link(&groups[i]) }
            }
            // Every formula is final now: each thing's chains are kept in the order a frame works them out.
            for n in actors.indices where !actors[n].frame.isEmpty { actors[n].frameOrder = Scene.frameOrder(actors[n].frame) }
            for i in groups.indices where !groups[i].frame.isEmpty { groups[i].frameOrder = Scene.frameOrder(groups[i].frame) }
        }

        /// What a refusal of an unknown name adds where a `hide` formula left the thing out.
        func leftOutNote(_ name: String) -> String {
            out[name].map { " (`\(name)` is left out by its `hide` formula, `\($0)`)" } ?? ""
        }

        /// Whether the shape `n` is the cast member file's: one of a use's shapes, or its label. A scene's own shape is the
        /// scene's wherever it is held, in a part or in a slot of a use.
        func ofCastMember(_ n: Int, parent: Int?) -> Bool {
            expanded.indices[n] != nil || CastMembers.isFaceShape(expanded.shapes[n]) || parent.flatMap({ groupCastMembers[$0] }) != nil
                || parent.map { expanded.takes[groupNames[$0]] != nil || expanded.taken.contains(groupNames[$0]) } == true
        }

        func group(_ table: Table) throws -> Int? {
            guard let name = try table.string("in") else { return nil }
            guard let i = groupIndex[name] else {
                throw LivenError("\(table.here("in")) names the group `\(name)`, which `[group]` does not have (it has: \(groupNames.joined(separator: ", ")))")
            }
            return i
        }

        func placement(_ i: Int) -> CGAffineTransform {
            let g = groupRest[i]
            return Scene.placement(Pose(x: g.x, y: g.y, w: g.w, h: g.h, tilt: g.tilt, skewX: g.skewX, skewY: g.skewY), group: true)
        }

        func scale(_ m: CGAffineTransform) -> Double { abs(Double(m.a * m.d - m.b * m.c)).squareRoot() }

        /// Group `i`'s space into the frame, each group at and above it at rest, its mark settled.
        func chain(_ i: Int?) throws -> CGAffineTransform {
            var m = CGAffineTransform.identity, up = i, steps = 0
            while let g = up, steps <= groupRest.count {
                try settleMark(g)
                m = m.concatenating(placement(g))
                up = groupRest[g].parent
                steps += 1
            }
            return m
        }

        /// How deep group `i`'s space lies in the world, away from the viewer, its own `depth` and those above it,
        /// each times the scale of the groups above it.
        func depthOf(_ i: Int?) throws -> Double {
            guard let g = i else { return 0 }
            let above = groupRest[g].parent
            return try depthOf(above) + (try groupRest[g].table.number("depth") ?? 0) * scale(try chain(above))
        }

        /// Refuses a set read from a group placed `on` a shape's part, whose place is known only once the shapes are.
        func atRest(_ i: Int?, _ key: String, _ what: String) throws {
            var up = i, steps = 0
            while let g = up, steps <= groupRest.count {
                if let on = groupRest[g].on, !acts.setSprites.contains(on.id) {
                    throw LivenError("\(key) \(what), but `\(groupRest[g].label)` stands `on` a shape's part, whose place is known only after: place it by `at`")
                }
                up = groupRest[g].parent
                steps += 1
            }
        }

        /// A point of the set `sprite`'s member in the frame, and how deep it lies.
        func world(_ p: SIMD3<Double>, of g: Int) throws -> (x: Double, y: Double, depth: Double) {
            let m = try chain(g)
            let q = CGPoint(x: p.x, y: -p.y).applying(m)
            return (Double(q.x), Double(q.y), try depthOf(g) - p.z * scale(m))
        }

        /// The set use `name`'s group and set, or the refusal of a name that is none.
        func setUse(_ name: String, _ key: String) throws -> (group: Int, set: SetFile) {
            guard acts.setSprites.contains(name), let g = groupIndex[name], let set = expanded.sets[name] else {
                throw LivenError("\(key) names `\(name)`, which is no sprite whose member is a set" + leftOutNote(name))
            }
            return (g, set)
        }

        /// Where the mark `on` names stands, in the frame, and how deep.
        func mark(_ on: On) throws -> (x: Double, y: Double, depth: Double) {
            let (g, set) = try setUse(on.id, on.key)
            guard let p = set.marks[on.part] else {
                throw LivenError("\(on.key) names the mark `\(on.part)`, which `\(on.id)` does not have" + (set.marks.isEmpty ? ": its member has no `[mark]`" : " (it has: \(set.marks.keys.sorted().joined(separator: ", ")))"))
            }
            try atRest(g, on.key, "names a mark of `\(on.id)`")
            return try world(p, of: g)
        }

        /// A place in the frame at a depth, in the space of group `parent`.
        func into(_ parent: Int?, _ w: (x: Double, y: Double, depth: Double), _ key: String) throws -> (x: Double, y: Double, depth: Double) {
            try atRest(parent, key, "places a thing on a mark")
            let m = try chain(parent)
            let s = scale(m)
            guard s > 0 else { throw LivenError("\(key) places a thing on a mark inside a group of no size") }
            let q = CGPoint(x: w.x, y: w.y).applying(m.inverted())
            return (Double(q.x), Double(q.y), (w.depth - (try depthOf(parent))) / s)
        }

        /// `t` with each move that stands `on` a mark arriving there: its `to` and `depth`, an offset where written.
        func marksInMoves(_ t: Table, parent: Int?) throws -> Table {
            func one(_ m: [String: Any], _ path: String) throws -> [String: Any] {
                guard let v = m["on"] as? String, let dot = v.lastIndex(of: "."), acts.setSprites.contains(String(v[..<dot])) else { return m }
                let mt = Table(m, path: path)
                let on = On(id: String(v[..<dot]), part: String(v[v.index(after: dot)...]), key: mt.here("on"))
                let placed = try into(parent, try mark(on), on.key)
                let off = try mt.numbers("to", count: [2]) ?? [0, 0]
                var out = m
                out["on"] = nil
                out["to"] = [placed.x + off[0], placed.y + off[1]]
                out["depth"] = placed.depth + (try mt.number("depth") ?? 0)
                return out
            }
            var values = t.values
            if let m = values["move"] as? [String: Any] {
                values["move"] = try one(m, t.path.isEmpty ? "move" : "\(t.path).move")
            } else if let list = values["move"] as? [Any] {
                values["move"] = try list.enumerated().map { k, e -> Any in
                    guard let m = e as? [String: Any] else { return e }
                    return try one(m, "\(t.path.isEmpty ? "move" : "\(t.path).move")[\(k)]")
                }
            } else {
                return t
            }
            return Table(values, path: t.path, written: t.written)
        }

        func settleMark(_ i: Int) throws {
            if markDone.contains(i) { return }
            guard let on = groupRest[i].on, acts.setSprites.contains(on.id) else { markDone.insert(i); return }
            if markBusy.contains(i) { throw LivenError("\(on.key): `\(groupRest[i].label)` stands on a mark of `\(on.id)`, which stands on it in turn") }
            markBusy.insert(i)
            if groupRest[i].fit != nil { throw LivenError("\(groupRest[i].table.here("fit")) beside a mark: a mark is a place, with no width to fit") }
            let placed = try into(groupRest[i].parent, try mark(on), on.key)
            groupRest[i].x += placed.x
            groupRest[i].y += placed.y
            let t = groupRest[i].table
            var values = t.values
            values["on"] = nil
            values["depth"] = placed.depth + (try t.number("depth") ?? 0)
            groupRest[i].table = Table(values, path: t.path, written: t.written)
            groupRest[i].on = nil
            markBusy.remove(i)
            markDone.insert(i)
        }

        /// The movie's shot whose group is the outermost above `parent`, or is `parent` itself. Every group's
        /// parent is known by now, so a shape's shot, and its light, are known before it is made.
        func shot(under parent: Int?) -> Int? {
            guard let shots = env.shots, var outer = parent else { return nil }
            var seen = 0
            while let up = groupRest[outer].parent, seen <= groupRest.count { outer = up; seen += 1 }
            return shots.shotIndex(ofGroup: groupNames[outer])
        }

        /// The pull of whatever is in `group`: its distance and every distance above it together, as
        /// `1 − Π(1 − d)`, toward `light`'s sky, `own` a shape's haze among them; nil where it stands near.
        func pull(in group: Int?, light: SceneLight?, own: Double = 0) -> Pull? {
            guard let light else { return nil }
            var near = 1 - own, g = group, seen = 0
            while let i = g, seen <= groupRest.count { near *= 1 - (distances[i] ?? 0); g = groupRest[i].parent; seen += 1 }
            return near < 1 ? Pull(sky: light.sky, share: 1 - near) : nil
        }

        /// `body` read in the style `pull` gives, or the style as written where there is none.
        func reading<T>(_ pull: Pull?, _ body: () throws -> T) throws -> T {
            guard let pull else { return try body() }
            return try env.reading(in: env.style.pulled(toward: pull.sky, by: pull.share), body)
        }

        /// The `path` or `text` shape an `along` names by its `id`, its outline measured about its center at its
        /// resting size; nil for a value that is no shape's `id`, which is then read as path data.
        func track(_ value: String, _ key: String) throws -> Along? {
            guard let n = ids[value] else {
                if out[value] != nil { throw LivenError("\(key) names `\(value)`, which no shape's `id` is" + leftOutNote(value)) }
                return nil
            }
            let r = shapeRest[n]
            if let word = r.shape as? Word {
                let measure = PathMeasure(word.outline(w: r.w, h: r.h))
                guard measure.length > 0 else { throw LivenError("\(key) names `\(value)`, whose outline has no length to travel") }
                return .shape(n, measure, key: key, name: value)
            }
            guard let path = r.shape as? PathShape else {
                throw LivenError("\(key) names `\(value)`, a `\(r.kind)`: a move travels along a `path` or a `text`")
            }
            if path.op != nil { throw LivenError("\(key) names `\(value)`, a path built by `op`: a move travels along a path written with `d`") }
            let measure = PathMeasure(path.outline(w: r.w, h: r.h))
            guard measure.length > 0 else { throw LivenError("\(key) names `\(value)`, whose outline has no length to travel") }
            return .shape(n, measure, key: key, name: value)
        }

        /// The shape a `clip` names by its `id`, which must have an outline and must not be the thing clipped.
        func clipShape(_ t: Table, own: Int?) throws -> Int? {
            guard let name = try t.string("clip") else { return nil }
            guard let n = ids[name] else {
                throw LivenError("\(t.here("clip")) names `\(name)`, which no shape's `id` is" + (ids.isEmpty ? "" : " (there are: \(ids.keys.sorted().joined(separator: ", ")))") + leftOutNote(name))
            }
            if n == own { throw LivenError("\(t.here("clip")) names this shape itself: a clip is another shape's outline") }
            guard shapeRest[n].shape is Outlined else {
                throw LivenError("\(t.here("clip")) names `\(name)`, a `\(shapeRest[n].kind)`, which has no outline to clip to; a shape with an outline has one (`liven shapes`)")
            }
            return n
        }

        /// The shape a `floor` names by its `id`, with an outline and a flat written `color`, the color its
        /// contact shadow is filled in, that color's shade at the light's amount, and the color of a contact patch,
        /// a tone deeper. Refused where no light stands.
        func floorShape(_ t: Table, own: Int?, light: SceneLight?) throws -> (shape: Int, ink: String, patch: String)? {
            guard let name = try t.string("floor") else { return nil }
            guard let light else {
                throw LivenError("\(t.here("floor")): a contact shadow falls under a scene's light, and this thing stands under none; give the movie, or its shot, a `[light]`")
            }
            guard let n = ids[name] else {
                throw LivenError("\(t.here("floor")) names `\(name)`, which no shape's `id` is" + (ids.isEmpty ? "" : " (there are: \(ids.keys.sorted().joined(separator: ", ")))") + leftOutNote(name))
            }
            if n == own { throw LivenError("\(t.here("floor")) names this shape itself: a floor is the shape a thing stands on") }
            guard shapeRest[n].shape is Outlined else {
                throw LivenError("\(t.here("floor")) names `\(name)`, a `\(shapeRest[n].kind)`, which has no outline to lay a shadow on")
            }
            guard let color = shapeRest[n].table.values["color"] as? String, env.style.gradients[color] == nil else {
                throw LivenError("\(t.here("floor")) names `\(name)`, which is painted " + (shapeRest[n].table.values["color"] == nil ? "in no written `color`" : "in a gradient") + ": a contact shadow is the floor's own flat color in shade")
            }
            let ink = try Shade.of(color, depth: light.amount, style: env.style)
            return (n, ink, try Shade.of(ink, depth: ContactShadow.patchDepth, style: env.style))
        }

        /// The shape a `trace` names by its `id`, checked as a `clip`'s is, and the width of the line it is traced
        /// with: `trace_width`, or the named shape's own stroke width.
        func traceShape(_ t: Table, own: Int?) throws -> (shape: Int, width: Double)? {
            guard let name = try t.string("trace") else {
                if t.values["trace_width"] != nil { throw LivenError("\(t.here("trace_width")) needs `trace`: the `id` of the shape whose line it is the width of") }
                return nil
            }
            guard let n = ids[name] else {
                throw LivenError("\(t.here("trace")) names `\(name)`, which no shape's `id` is" + (ids.isEmpty ? "" : " (there are: \(ids.keys.sorted().joined(separator: ", ")))") + leftOutNote(name))
            }
            if n == own { throw LivenError("\(t.here("trace")) names this shape itself: a trace is another shape's line") }
            guard let outlined = shapeRest[n].shape as? Outlined else {
                throw LivenError("\(t.here("trace")) names `\(name)`, a `\(shapeRest[n].kind)`, which has no outline to trace; a shape with an outline has one (`liven shapes`)")
            }
            let width = try t.number("trace_width", or: outlined.paint.width)
            guard width > 0 else { throw LivenError("\(t.here("trace_width")) is more than 0: the line's width in pixels") }
            return (n, width)
        }

        /// The shapes a boolean path's `of` names, in order: each a shape with an outline, and not the path itself.
        /// A shell or a relief whose region is built from art names its art the same way.
        func operands(_ s: Table, _ shape: Shape, own: Int) throws -> [Int] {
            let path = shape as? PathShape
            let of = path?.op != nil ? path!.of : (shape as? MeshShape)?.shell?.of ?? (shape as? ReliefShape)?.of ?? (shape as? RegionShape)?.of ?? []
            return try of.enumerated().map { i, name in
                // A cast shade's two operands are written as `cast` and `onto`, and named so.
                let key = path?.reach == nil ? "of[\(i)]" : (i == 0 ? "cast" : "onto")
                guard let n = ids[name] else {
                    throw LivenError("`\(s.path).\(key)` names `\(name)`, which no shape's `id` is" + (ids.isEmpty ? "" : " (there are: \(ids.keys.sorted().joined(separator: ", ")))") + leftOutNote(name))
                }
                if n == own { throw LivenError("`\(s.path).\(key)` names this \(path == nil ? "shell itself: its region is built from art laid on the mesh it lies on" : "path itself: a path is built from other shapes")") }
                guard shapeRest[n].shape is Outlined else {
                    throw LivenError("`\(s.path).\(key)` names `\(name)`, a `\(shapeRest[n].kind)`, which has no outline; a shape with an outline has one (`liven shapes`)")
                }
                return n
            }
        }

        func inheritedJaunt(_ parent: Int?) -> Double {
            parent.flatMap { jauntsUp[$0] } ?? writtenJaunt ?? env.style.motion.jaunt
        }

        /// For each group, its own value, else the nearest group's above it that has one, else nil: each group's answer
        /// is its parent's where it has none, so every group is walked once. A loop of parents, which the file cannot
        /// write, ends the walk as the one-by-one walk it stands in for did, with none.
        func nearestUp<T>(_ own: [T?]) -> [T?] {
            var found = [T?](repeating: nil, count: own.count)
            var done = [Bool](repeating: false, count: own.count)
            for start in own.indices where !done[start] {
                // The chain from `start` up to the first group whose answer is known, or that has its own, or the root.
                var chain: [Int] = []
                var onChain = Set<Int>()
                var up: Int? = start
                var answer: T?
                while let u = up {
                    if done[u] { answer = found[u]; break }
                    if !onChain.insert(u).inserted { break }
                    chain.append(u)
                    if let value = own[u] { answer = value; break }
                    up = groupRest[u].parent
                }
                for u in chain.reversed() {
                    if let value = own[u] { answer = value }
                    found[u] = answer
                    done[u] = true
                }
            }
            return found
        }

        /// How far toward its material's real end a shape's table is drawn as it is built: its own `real`, else the
        /// nearest group's above it, else the movie's or its style's, as `Scene.resolveReals` resolves it afterwards.
        func realOf(_ s: Table, parent: Int?) throws -> Double {
            if let own = try Real.read(s) { return own }
            var up = parent
            var seen: Set<Int> = []
            while let u = up, seen.insert(u).inserted {
                if let r = try Real.read(groupRest[u].table) { return r }
                up = groupRest[u].parent
            }
            return try Real.read(t) ?? env.style.real
        }

        /// The name of the material a shape's table is made of as it is built, before the groups' acts are read: its
        /// own `material`, else the nearest group's above it, as `Scene.resolveMaterials` resolves it afterwards.
        func madeOf(_ s: Table, parent: Int?) -> String? {
            if let own = s.values["material"] as? String { return own }
            var up = parent
            var seen: Set<Int> = []
            while let u = up, seen.insert(u).inserted {
                if let name = groupRest[u].table.values["material"] as? String { return name }
                up = groupRest[u].parent
            }
            return nil
        }

        func made(_ own: String?, under parent: Int?, in t: Table) -> Material {
            let name = own ?? parent.flatMap { materialsUp[$0] }
            var material = name.flatMap { env.style.material($0) } ?? Material.neutral
            if let mass = Table.double((t.values["physics"] as? [String: Any])?["mass"]), mass > 0 { material.weight = mass }
            return material
        }

        /// A name of one or two characters, which nobody reading the timeline can follow.
        func short(_ name: String) -> Bool { name.count <= 2 }

        func first(_ r: Rest) -> Bool { r.address.map { noted.insert($0).inserted } ?? true }

        func origin(_ r: Rest) throws -> (x: Double, y: Double) {
            guard r.on != nil else { return (0, 0) }
            let at = try r.table.numbers("at", count: [2]) ?? [0, 0]
            return (r.x - at[0], r.y - at[1])
        }
    }
}
