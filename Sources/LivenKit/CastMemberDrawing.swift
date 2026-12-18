import Foundation

/// A cast member file drawn standing alone: one use of it, so an editor can show a cast member and change it as it changes a scene.
///
/// The drawing is a `Scene` made the way a scene holding the one use is made, so it draws what that scene draws.
/// What differs is whose file it is: every shape has its address in the cast member file (`shape[0]` onward, as
/// `SceneFile` reads that file), in `layout(at:)` and in `schedule`; the use itself, which no file writes, is not
/// listed; and the layout's `origin` says where the cast member's origin stands in the frame, since a cast member's shapes are
/// written in the cast member's own space.
///
/// What stands round the cast member is one of two things:
///
/// - **A scene it is used in** (`scene`): that scene's style, size, frame rate and beats, the `with` of one of its
///   uses of the cast member (`use`, an address such as `shape[12]`; with none, its first use of this cast member), and its
///   `end`. The use is placed at the center of the frame with its `clock`, and with none of the use's own acts.
/// - **Nothing** (`scene` nil): the params' defaults, in the built-in look or the style named, on a frame fitted
///   to the cast member's shapes as they stand at rest with room for a shadow round them.
///
/// Beside a scene the cast member plays on its use's clock; alone, on the frame's. Either way a cast member may name a beat nothing
/// here supplies. Such a time reads as 0 seconds, where a scene would refuse it, and the beat is listed in
/// `env.missingBeats`. Where no `end` is given
/// the drawing lasts until its last act is over and half a second more; a cast member in which nothing moves is one frame.
///
/// `size`, when given, is the use's `size`: the height it is drawn at, which chooses its form and sets its scale.
/// `given` is a `with` laid over the one the host's use writes, or the use's only one when there is no host; a name
/// the cast member does not declare is refused as a scene's use refuses it.
///
/// `text`, when given, is drawn in the place of the file's contents, as `loadDrawing(text:at:)` draws a scene's
/// text: an editor draws an edit this way before it is saved. The cast member's name is the file's, so its pictures are
/// still found beside `url`.
///
/// `pose`, when given, is one of the cast member's `[pose.<name>]` or `rest`: the member is drawn standing in it, one
/// frame with no acts, as a scene is drawn in a state. A name the cast member has no pose of is refused, its poses listed.
/// `play`, when given, is one of its `[gesture.<name>]`, played once by the use from the drawing's start, so a gesture
/// is seen on a member drawn alone. `visit`, when given, is one of its poses other than `rest`, which the use goes to
/// from rest and back again (`Visit`), so a pose is seen reached as a movie's `[[go]]` would reach it; the frame is
/// fitted to the member at rest and in that pose both. `expression`, when given, is the use's `expression`: one of the host movie's or of the
/// member's face set, the member's face drawn in it; `expressions` are expressions laid over the host movie's own,
/// each a face table by its name, which a member drawn with no movie may then be drawn in. `wearing` is laid on the
/// use as a movie's sprite writes its face: its `expression`, `face` and `head`, so a member is seen in a face that no
/// file says; an `expression` given apart wins over the one it holds. `jaunt`, when given, is the use's `jaunt`, so a
/// member's gestures and carriage are seen at a setting no file says.
///
/// `steady`, for a member drawn with no movie, draws it in the one frame that holds it at rest, held in each of its
/// poses, through every frame of a visit to each, and through every frame of each of its gestures, with the use
/// placed in it at one place: so the member is drawn at one size and one place whatever `pose`, `play` or `visit`
/// asks, and a gesture that reaches out stays in the frame. Off, the frame is fitted to what this drawing shows
/// alone, as above. Beside a movie the frame is the movie's either way.
///
/// The load runs on a stack of `Cores.stackSize` (`Cores.deep`), whatever thread asks: a member's poses are read
/// up through every group it nests in, and a dispatch worker's half a megabyte runs out where that does not. A stop
/// installed on this thread (`LoadStop`) stops it as it stops a movie's load.
public func loadDrawing(castMember url: URL, text: String? = nil, scene: URL? = nil, use: SceneFile.Address? = nil, style styleName: String? = nil, styles: URL? = nil, moves: URL? = nil, fonts: URL? = nil, behaviors: URL? = nil, bingo: URL? = nil, size useSize: Double? = nil, with given: [String: Any] = [:], pose: String? = nil, play gesture: String? = nil, visit: String? = nil, expression: String? = nil, expressions extra: [String: Any] = [:], wearing: [String: Any] = [:], view chosen: String? = nil, steady: Bool = false, jaunt: Double? = nil, bake: BakeExtent = .whole) throws -> Scene {
    try LoadStop.stoppable(nil) {
        try Cores.deep {
            try castMemberDrawing(url, text: text, scene: scene, use: use, style: styleName, styles: styles, moves: moves, fonts: fonts, behaviors: behaviors, bingo: bingo, size: useSize, with: given, pose: pose, play: gesture, visit: visit, expression: expression, expressions: extra, wearing: wearing, view: chosen, steady: steady, jaunt: jaunt, bake: bake)
        }
    }
}

/// `loadDrawing(castMember:)` worked out, on the stack it was given.
private func castMemberDrawing(_ url: URL, text: String?, scene: URL?, use: SceneFile.Address?, style styleName: String?, styles: URL?, moves: URL?, fonts: URL?, behaviors: URL?, bingo: URL?, size useSize: Double?, with given: [String: Any], pose: String?, play gesture: String?, visit: String?, expression: String?, expressions extra: [String: Any], wearing: [String: Any], view chosen: String?, steady: Bool, jaunt: Double?, bake: BakeExtent) throws -> Scene {
    let name = url.deletingPathExtension().lastPathComponent
    let text = try text ?? String(contentsOf: url, encoding: .utf8)

    var style: Style
    var size: [Double]?
    var fps = 30.0
    var beats: [String: Any] = [:]
    // The host's `[physics]`, so a cast member simulates under the gravity, rate and walls it does in the scene.
    var physics: Any?
    var with: [String: Any] = [:]
    // The use's `clock`, so the cast member plays on the time it plays on in the scene.
    var clock: Any?
    // The host's `end`: a number, or for a host that uses Bingo, a formula the scene built here works out.
    var end: Any?
    var block: Any?
    var sources = [url]
    // The host's data, which a use's `with` may name for a list param.
    var data = SceneData()
    // What the host refers to, so the cast member stands in the frame, look and names the scene has.
    var referral: Referral?
    // The host's own expressions, which the use may name.
    var expressions: Any?
    // The host's own light, which the use stands under as the movie's things do.
    var light: SceneLight?
    if let scene {
        let hostText = try String(contentsOf: scene, encoding: .utf8)
        // A beat of the host that quotes its narration is worked out to its word's time, as the scene does.
        let referred = try Refer.resolve(try sceneValues(hostText, at: scene), text: hostText, at: scene)
        referral = referred.referral
        sources += referred.referral?.files ?? []
        var hostValues = referred.values
        let cues = try Cues.resolve(&hostValues, words: sceneWords(handed: nil, scene: scene))
        if let file = cues.words?.file { sources.append(file) }
        let host = Table(hostValues, path: "")
        style = try sceneStyle(host, at: scene, style: styleName, styles: styles)
        size = try host.numbers("size", count: [2]) ?? [1080, 1920]
        fps = try host.number("fps", or: 30)
        beats = try host.table("beats")?.values ?? [:]
        physics = host.values["physics"]
        expressions = host.values["expression"]
        // A host seen through one of this set's views stands under the set's light, as the movie itself does.
        let setLight = try SceneLight.ofSet(hostValues, style: style) { $0 == name ? try? Upgrade.values(try TOML.parse(text)) : nil }
        light = try SceneLight.read(hostValues, shots: nil, style: style, under: setLight).movie
        end = Table.double(host.values["end"])
        if BingoValues.uses(host.values) {
            block = host.values["bingo"]
            if let written = host.values["end"] as? String, BingoValues.isExpression(written) { end = written }
        }
        // A use may be cast by a template, so its `cast-member` is read with its template laid under it.
        let entries = try Templates.castings(host.tables("shape"), templates: host.table("template"))
        let entry: Table?
        if let use {
            guard use.steps.count == 2, case .key("shape") = use.steps[0], case .index(let n) = use.steps[1], entries.indices.contains(n), try entries[n].string("cast-member") == name else {
                throw LivenError("`\(use)` of \(scene.lastPathComponent) is not a use of the cast member `\(name)`")
            }
            entry = entries[n]
        } else {
            entry = try entries.first { try $0.string("cast-member") == name }
        }
        with = try entry?.table("with")?.values ?? [:]
        // Drawn alone, the member is drawn and not the movie's time: a param the host moves by a formula of the time
        // is left at the member's own default.
        if let entry, with.values.contains(where: { ($0 as? String).map(BingoValues.isExpression) ?? false }) {
            let frame = (w: size![0], h: size![1])
            let shared = try SharedBingo(blocks: referral?.blocks ?? [], folders: ([scene.deletingLastPathComponent()] + (referral?.folders ?? [])).map { $0.appendingPathComponent("bingo", isDirectory: true) } + (bingo.map { [$0] } ?? [])).program()
            let (program, hostBeats, _, _) = try BingoValues.beatsAndProgram(host.values, frame: frame, shared: shared)
            let scope = Bingo.Scope(program: program, beats: hostBeats, frame: frame, style: style)
            for (k, v) in with {
                guard let s = v as? String, BingoValues.isExpression(s),
                      let kept = try? Bingo.Kept(text: s, scope: scope, path: "\(entry.path).with.\(k)"), !kept.still else { continue }
                with[k] = nil
            }
        }
        clock = entry?.values["clock"]
        data = try SceneData.read(host.values["data"], order: dataOrder(host.values, text: hostText, at: scene).merging(referred.dataOrder) { own, _ in own }, folder: scene.deletingLastPathComponent(), beside: FolderExport.dataFile(for: scene), sources: &sources)
        // A use with `each` is drawn as its first copy: its `with` worked out in the host's names with `i = 0`, and
        // over a list, filled with the first row's fields. An empty list has no first copy, so the cast member is drawn
        // with its own defaults.
        if let entry, let each = entry.values["each"] {
            let frame = (w: size![0], h: size![1])
            let shared = try SharedBingo(blocks: referral?.blocks ?? [], folders: ([scene.deletingLastPathComponent()] + (referral?.folders ?? [])).map { $0.appendingPathComponent("bingo", isDirectory: true) } + (bingo.map { [$0] } ?? [])).program()
            let (program, hostBeats, _, _) = try BingoValues.beatsAndProgram(host.values, frame: frame, shared: shared)
            var scope = Bingo.Scope(program: program, beats: hostBeats, frame: frame, lists: data.lists, style: style)
            let repeats = try BingoValues.repeats(each, at: "\(entry.path).each", in: scope)
            scope.each = (0, max(repeats.n, 1))
            if repeats.n == 0 {
                with = [:]
            } else {
                if repeats.list != nil {
                    with = try BingoValues.fill(with, fields: repeats.values(0), from: ["`\(repeats.name ?? "the list")`"], at: "\(entry.path).with") as? [String: Any] ?? with
                    if let keyed = clock as? [String: Any] {
                        clock = try BingoValues.fill(keyed, fields: repeats.values(0), from: ["`\(repeats.name ?? "the list")`"], at: "\(entry.path).clock")
                    }
                }
                with = try BingoValues.evaluate(with, at: "\(entry.path).with", in: scope).value as? [String: Any] ?? with
            }
            // A keyed clock's values worked out as the first copy's; a formula clock is carried as its text.
            if let keyed = clock as? [String: Any] {
                clock = try BingoValues.evaluate(keyed, at: "\(entry.path).clock", in: scope).value as? [String: Any] ?? keyed
            }
        }
        sources.append(scene)
    } else {
        style = try Style.load(name: styleName ?? "tug", dir: styles, overrides: [:])
    }
    if let file = style.file { sources.append(file) }
    with.merge(given) { $1 }
    // A set is seen through its first view, or the one asked for, and a set that asks for haze stands under a light.
    let member = try? CastMemberFile(name: name, text: text)
    if let chosen, member?.views.contains(chosen) != true {
        let views = member?.views ?? []
        throw LivenError("the view `\(chosen)` is not one of \(name)'s" + (views.isEmpty ? ": it has no `[view]`" : " (it has: \(views.joined(separator: ", ")))"))
    }
    let shownView = chosen ?? member?.views.first
    if light == nil, member?.hazy == true {
        light = SceneLight.panel(style: style)
    }
    // A set drawn by itself stands under its own light: the manner's fixed light with the keys its `[light]` writes.
    if scene == nil, let values = try? Upgrade.values(try TOML.parse(text)), let own = try SetFile.light(values, member: name) {
        var lit = light ?? SceneLight.panel(style: style)
        let table = Table(own, path: "cast member \(name): light")
        let n = try SceneLight.numbers(table)
        if own["from"] != nil { lit.from = n.from }
        if own["amount"] != nil { lit.amount = n.amount }
        if own["shine"] != nil { lit.shine = n.shine }
        if own["soft"] != nil {
            let soft = try table.number("soft", or: SceneLight.defaultSoft)
            guard soft >= 0 else { throw LivenError("\(table.here("soft")) is how wide a cast shade's edge is, px, 0 or more") }
            lit.soft = soft
        }
        if let sky = try table.string("sky") { lit.sky = try style.hex(sky) }
        light = lit
    }

    // A member in depth drawn alone with no view of its own is seen by an orthographic camera facing the frame, the
    // flat lens's own projection, so it is drawn at the size it is measured at; known once the probe is read.
    var inDepth = false
    func build(size: [Double], at: [Double], end: Any?, bake extent: BakeExtent, pose: String? = pose, play gesture: String? = gesture, visit: String? = visit) throws -> Scene {
        var placed: [String: Any] = ["cast-member": name, "at": at]
        if let useSize { placed["size"] = useSize }
        if !with.isEmpty { placed["with"] = with }
        if let clock { placed["clock"] = clock }
        if let gesture { placed["play"] = ["gesture": gesture, "at": 0.0] }
        for key in ["expression", "face", "head"] { if let value = wearing[key] { placed[key] = value } }
        if let expression { placed["expression"] = expression }
        if let jaunt { placed["jaunt"] = jaunt }
        var shapes: [[String: Any]] = [placed]
        // A member that rides a route is drawn alone standing at the start of one: a straight route from its place in
        // the world toward the viewer, so it faces out and its walk reads a route it is on. Drawn nowhere.
        if member?.ridesRoute == true {
            let id = "\(name)-route"
            shapes[0]["at"] = nil
            shapes[0]["route"] = id
            shapes[0]["travel"] = 0.0
            let x = at[0], y = size[1] - at[1]
            shapes.append(["kind": "route", "id": id, "through": [[x, y, 0.0], [x, y, 1000.0]]])
        }
        var values: [String: Any] = ["size": size, "fps": fps, "shape": shapes]
        if let shownView { values["camera"] = ["view": "\(name)#1.\(shownView)"] } else if inDepth { values["camera"] = ["kind": "orthographic"] }
        if let visit { values["go"] = Visit.goes(use: "\(name)#1", to: visit) }
        if !beats.isEmpty { values["beats"] = beats }
        if let end { values["end"] = end }
        if let block { values["bingo"] = block }
        if let physics { values["physics"] = physics }
        if !extra.isEmpty {
            values["expression"] = ((expressions as? [String: Any]) ?? [:]).merging(extra) { $1 }
        } else if let expressions {
            values["expression"] = expressions
        }
        let env = Env(width: size[0], height: size[1], fps: fps, style: style, bindings: Bindings(), folder: url.deletingLastPathComponent(), lenient: true, props: url.deletingLastPathComponent(), moves: moves, fonts: fonts, behaviors: behaviors, bingo: bingo)
        env.styles = styles
        env.light = light
        env.camera = try SceneCamera.read(values, shots: nil, frame: (size[0], size[1])).movie
        env.data = data
        env.referral = referral
        env.referredFolders = referral?.folders ?? []
        env.alone = (name, text)
        env.movesBeside = scene?.deletingLastPathComponent()
        env.sources = sources
        return try Scene(Table(values, path: ""), env, picture: pose, bake: extent)
    }

    // Once to see what the cast member holds: where its shapes rest, and when its last act is over. A written `end` keeps
    // a cast member whose shapes never leave from being refused for it, and 0 is as good as any here.
    let probe = try build(size: size ?? [2, 2], at: size.map { [$0[0] / 2, $0[1] / 2] } ?? [0, 0], end: end ?? 0, bake: .later)
    inDepth = !probe.useRigs.isEmpty
    if end == nil, !probe.isStill {
        let over = probe.schedule.items.flatMap(\.acts).map(\.end).filter(\.isFinite).max() ?? 0
        end = max(over, visit == nil ? 0 : Visit.end) + 0.5
    }
    if let size { return try build(size: size, at: [size[0] / 2, size[1] / 2], end: end, bake: bake) }

    // The frame fitted to the shapes as they stand in the pose drawn, at rest for none, in the cast member's space at the
    // scale the use is drawn at, with the use placed so that box is centered: a lid a pose lifts stays in the frame.
    // A shape in a part of the rig is written from its part's joint, so each corner is carried out through every
    // group the shape is in, by that group's place, scale and turn in the pose. A shape that has an outline is
    // measured by it, as it stands in the frame, and not by its box: a part written in the cast member's whole box and
    // turned at its joint would otherwise claim that whole box turned, and the member be drawn small in its frame. A
    // face's shape is always measured by its outline, a flat line among them, whose bounds have no area: its box is
    // the face set's, which says nothing of how large the member is.
    // A pose visited is measured at rest and again while it is held, so neither leaves the frame.
    var lo = (x: Double.infinity, y: Double.infinity), hi = (x: -Double.infinity, y: -Double.infinity)
    func measure(_ probe: Scene, at moments: [Double], posed: Bool) {
        func stand(_ a: Scene.Actor, _ t: Double) -> (x: Double, y: Double, w: Double, h: Double, tilt: Double) {
            if posed || t > 0, let (p, _) = probe.pose(a, t) { return (p.x, p.y, p.w, p.h, p.tilt) }
            return (a.x, a.y, a.w, a.h, a.tilt)
        }
        for (t, (n, a)) in moments.flatMap({ t in probe.actors.enumerated().map { (t, $0) } }) {
            // A route is drawn nowhere and claims no place.
            if a.shape is RouteShape { continue }
            // A form or a mark in depth by what it draws: its outline as the flat lens sees it, a mesh's box of its
            // bounds' projected corners, and nothing where it is not drawn.
            if probe.formPlaces[n] != nil {
                guard let (p, _) = probe.framePose(a, t), let drawn = probe.formDrawn(n, p, at: t, lens: probe.formLens(nil)) else { continue }
                let local = drawn.path ?? (drawn.surface == nil ? (drawn.shape as? Outlined)?.outline(w: drawn.w, h: drawn.h) : nil)
                let box = (local?.boundingBoxOfPath ?? CGRect(x: -drawn.w / 2, y: -drawn.h / 2, width: drawn.w, height: drawn.h)).applying(drawn.transform)
                guard !box.isNull, !box.isInfinite else { continue }
                lo = (min(lo.x, box.minX), min(lo.y, box.minY))
                hi = (max(hi.x, box.maxX), max(hi.y, box.maxY))
                continue
            }
            if let box = probe.frameOutline(n, t)?.path.boundingBoxOfPath, !box.isNull, !box.isInfinite, !box.isEmpty || probe.isFaceShape(n) {
                lo = (min(lo.x, box.minX), min(lo.y, box.minY))
                hi = (max(hi.x, box.maxX), max(hi.y, box.maxY))
                continue
            }
            let at = stand(a, t)
            for c in SceneLayout.Outline(x: at.x, y: at.y, w: at.w, h: at.h, tilt: at.tilt).corners {
                var p = c
                var up = a.parent
                while let i = up {
                    let g = stand(probe.groups[i], t)
                    let s: Double = abs(g.w), turn: Double = g.tilt * .pi / 180
                    let rx: Double = p.x * cos(turn) - p.y * sin(turn), ry: Double = p.x * sin(turn) + p.y * cos(turn)
                    p = (g.x + s * rx, g.y + s * ry)
                    up = probe.groups[i].parent
                }
                lo = (min(lo.x, p.x), min(lo.y, p.y))
                hi = (max(hi.x, p.x), max(hi.y, p.y))
            }
        }
    }
    if steady {
        // Every frame of a stretch the member moves through, from its start to `until`, at the frame rate.
        func frames(through until: Double) -> [Double] { (0...Int((until * fps).rounded(.up))).map { Double($0) / fps } }
        let rig = try CastMemberFile(name: name, text: text)
        let rest = try build(size: [2, 2], at: [0, 0], end: 0, bake: .later, pose: nil, play: nil, visit: nil)
        measure(rest, at: [0], posed: false)
        for p in rig.poses where p != "rest" {
            let visited = try build(size: [2, 2], at: [0, 0], end: 0, bake: .later, pose: nil, play: nil, visit: p)
            measure(visited, at: frames(through: Visit.end), posed: false)
        }
        for g in rig.gestures {
            let played = try build(size: [2, 2], at: [0, 0], end: 0, bake: .later, pose: nil, play: g, visit: nil)
            let over = played.schedule.items.flatMap(\.acts).map(\.end).filter(\.isFinite).max() ?? 0
            measure(played, at: frames(through: over), posed: false)
        }
    } else {
        measure(probe, at: visit == nil ? [0] : [0, Visit.held], posed: pose != nil)
    }
    if !lo.x.isFinite { lo = (-200, -200); hi = (200, 200) }
    let margin = max(40, 0.1 * max(hi.x - lo.x, hi.y - lo.y))
    // Even sides, so the frame can be written in every movie format.
    func side(_ length: Double) -> Double { 2 * ((length + 2 * margin) / 2).rounded(.up) }
    let fitted = [side(hi.x - lo.x), side(hi.y - lo.y)]
    return try build(size: fitted, at: [fitted[0] / 2 - (lo.x + hi.x) / 2, fitted[1] / 2 - (lo.y + hi.y) / 2], end: end, bake: bake)
}

/// A scene file's text as values: TOML, or JSON for a file named `.json`.
func sceneValues(_ text: String, at url: URL) throws -> [String: Any] {
    guard url.pathExtension == "json" else { return try upgraded(try TOML.parse(text), at: url) }
    guard let d = try JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: Any] else { throw LivenError("\(url.path) is not a JSON object") }
    return try upgraded(d, at: url)
}

/// A scene's parsed values in today's names (`Upgrade`), a table that mixes an old key and its new name refused
/// with the file's path.
private func upgraded(_ values: [String: Any], at url: URL) throws -> [String: Any] {
    do { return try Upgrade.values(values) } catch { throw LivenError("\(url.path): \(error)") }
}

/// The style a scene is drawn in: the one the caller names, else the scene's `style.name`, else `tug`, under the
/// scene's own `[style]` overrides. A path the scene writes is read from the scene's folder; one the caller gives,
/// from where the caller is. A style the scene names that is found nowhere is drawn in the fallback look, with a
/// note (`Style.missingNote`); one the caller names is refused.
func sceneStyle(_ t: Table, at url: URL, style styleName: String?, styles: URL?) throws -> Style {
    let look = try t.table("style")
    var overrides = look?.values ?? [:]
    overrides["material"] = nil
    var style = try Style.load(
        name: try styleName ?? look?.string("name") ?? "tug", dir: styles, overrides: overrides,
        folder: styleName == nil ? url.deletingLastPathComponent() : nil, standIn: styleName == nil)
    // A movie's own materials, `[material.<name>]` at its top or under its `[style]`, each over its style's by name
    // and replacing it whole, read against the movie's file so a refusal names it.
    for tables in [try look?.table("material"), try t.table("material")].compactMap({ $0 }) {
        style.materials.merge(try Material.read(tables, source: url.path)) { _, movie in movie }
        // A `[material] real` there sets the style's dial for this movie, under the movie's own top-level `real`.
        do { style.real = try Real.read(tables) ?? style.real } catch { throw LivenError("\(url.path): \(error)") }
        // A `[material] tone` sets the tone curve a light of this movie takes where it writes none of its own.
        do { style.tone = try Tone.read(tables) ?? style.tone } catch { throw LivenError("\(url.path): \(error)") }
    }
    try style.checkMaterials()
    return style
}

/// A pose visited by a cast member drawn alone: the use goes to it from rest, holds it, and goes back, as two of a
/// movie's `[[go]]` with `use` would write it.
public enum Visit {
    /// When the go to the pose starts, how long each go takes, and how long the pose is held between them.
    public static let start = 0.3, dur = 0.6, hold = 1.0
    /// A moment the pose is held, at which it is measured for the frame.
    public static var held: Double { start + dur + hold / 2 }
    /// When the go back to rest has finished.
    public static var end: Double { start + 2 * dur + hold }

    static func goes(use: String, to pose: String) -> [[String: Any]] {
        [["use": use, "to": pose, "at": start, "dur": dur],
         ["use": use, "to": "rest", "at": start + dur + hold, "dur": dur]]
    }
}
