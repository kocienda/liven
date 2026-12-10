import AppKit
import LivenEngine

extension Scene {
    // Reading takes two passes, because an anchor may name a shape further down the file: first where each
    // group and shape stands at rest, then the anchors, and only then the acts, which start from settled places.

    /// Where a thing that says `on` stands: the `id` of the shape or the sprite it names, the part of it, and the
    /// key a refusal names.
    struct On { var id: String, part: String, key: String }
    /// A group or a shape as it stands at rest, before its anchor is resolved and its acts are read.
    struct Rest {
        var table: Table
        /// How an error names it: `group.phone`, `shape[3]`.
        var label: String
        /// The shape's kind; empty for a group.
        var kind: String
        var shape: Shape?
        var x: Double, y: Double, w: Double, h: Double, tilt: Double
        var parent: Int?
        var on: On?
        var fit: Double?
        var address: SceneFile.Address?
        var skewX = 0.0, skewY = 0.0
        var pivot: Pivot? = nil
        /// Which copy it is of its own `each`.
        var copy: SceneLayout.Copy? = nil
        /// The light it stands under, its shot's or the movie's; nil on a panel.
        var light: SceneLight? = nil
        /// How far it stands, toward that light's sky.
        var pull: Pull? = nil
    }

    /// What a thing's acts are read by, from where its table stands in the movie, once a movie's markers are known: the
    /// readers `Scene.init` once held as nested functions over its locals, now a value of their own so that each phase
    /// of the load takes what it reads as an argument. The state a reader leans on, the shot and the jaunt and material
    /// a named move works its arithmetic with, is set by whoever reads a thing's acts, just before it reads them.
    final class ActReader {
        let env: Env
        let beats: [String: Double]
        let motion: Style.Motion
        /// The shot the thing whose acts are being read stands in, by its outermost group: a cast member's shapes and
        /// parts are written at the cast member file's places, not under `shot.`, and read their markers in the shot's time.
        var timeShot: Int?
        /// The jaunt a thing's named move works its arithmetic with, and its material, which `trip_time` and
        /// `material` read there, set as each thing's acts are read.
        var actJaunt: Double
        var actMaterial = Material.neutral
        /// The uses whose members are sets, by the use's name: a `"<sprite>.<mark>"` names one of them.
        var setSprites = Set<String>()

        init(env: Env, beats: [String: Double], jaunt: Double) {
            self.env = env
            self.beats = beats
            self.motion = env.style.motion
            self.actJaunt = jaunt
        }

        /// A time: seconds, or a beat's name, read in its shot's own time inside a movie's shot.
        func time(_ table: Table, _ key: String) throws -> Double? {
            guard let v = table.values[key] else { return nil }
            if let d = Table.double(v) { return d }
            guard let s = v as? String else { throw LivenError("\(table.here(key)) is a time: seconds, or a beat's name" + table.note(key)) }
            // Inside a movie's shot, a marker reads in the shot's own time.
            var here = beats
            if let shots = env.shots, let k = shots.shotIndex(ofPath: table.path) ?? timeShot {
                here = shots.beats(ofShot: k, scene: beats)
            }
            return try Scene.seconds(s, beats: here, env: env, at: table.here(key))
        }

        // The acts a shape and a group share, read by one piece of code each.
        func ease(_ t: Table) throws -> Curve? {
            do {
                return try Curve.read(t.values["ease"], at: t.path.isEmpty ? "ease" : "\(t.path).ease")
            } catch let e as LivenError where !t.note("ease").isEmpty {
                // A formula that gave no curve says what it gave.
                throw LivenError(e.description + t.note("ease"))
            }
        }
        /// A named move's use, worked out into a table holding the act it becomes; a folder's move file is then
        /// among the files the drawing was made from.
        func expand(_ use: Any, key: String, index: Int?, in s: Table, base: SceneFile.Address?, trip: (to: [Double], start: [Double])? = nil) throws -> (table: Table, named: MoveUse) {
            let path = (s.path.isEmpty ? key : "\(s.path).\(key)") + (index.map { "[\($0)]" } ?? "")
            let address = base.map { SceneFile.Address($0.steps + [.key(key)] + (index.map { [.index($0)] } ?? [])) }
            // What the use was written as where a formula gave one of its values, so a refusal can quote it.
            let written = index.map { k in (s.written[key] as? [Any]).flatMap { k < $0.count ? $0[k] : nil } } ?? s.written[key]
            let e = try env.catalog.expand(use, key: key, index: index, at: path, address: address, frame: (env.width, env.height), snap: beats["snap"], time: time, jaunt: actJaunt, material: actMaterial,
                                           written: written as? [String: Any] ?? [:], trip: trip)
            if let name = (use as? String) ?? ((use as? [String: Any])?["move"] as? String), let file = try env.catalog.move(named: name)?.source, !env.sources.contains(file) {
                env.sources.append(file)
            }
            return (e.table, e.named)
        }
        func readEnter(_ s: Table, x: Double, y: Double, group: Bool, base: SceneFile.Address?) throws -> Enter {
            var s = s
            var named: MoveUse?
            if let use = s.values["enter"] {
                for k in ["fly", "appear"] where s.has(k) { throw LivenError("\(s.here("enter")) and \(s.here(k)) are both here: a thing arrives one way") }
                (s, named) = try expand(use, key: "enter", index: nil, in: s, base: base)
            }
            if let f = try s.table("fly") {
                try f.only(["land", "from", "from_at", "flight", "spin", "scale", "fade", "ease", "arc"])
                var fx = x, fy = y
                if let abs = try f.numbers("from_at", count: [2]) { fx = abs[0]; fy = abs[1] }
                else if let off = try f.numbers("from", count: [2]) { fx = x + off[0]; fy = y + off[1] }
                else { throw LivenError("\(f.path) needs `from` (an offset from rest) or `from_at` (a place in the frame)") }
                let scale = try Scene.scale(f, group: group)
                return .fly(Fly(
                    land: try f.require("land", try time(f, "land")), flight: try f.number("flight", or: motion.flight), fromX: fx, fromY: fy,
                    spin: try f.number("spin", or: motion.spin), scale: scale.one ?? 1, fade: try f.number("fade", or: 0), ease: try ease(f), named: named, stretch: scale.two, arc: try f.number("arc", or: 0)))
            } else if let a = try s.table("appear") {
                try a.only(["at", "dur", "scale", "ease", "spin", "hinge", "parts"])
                let scale = try Scene.scale(a, group: group)
                return .appear(Appear(at: try a.require("at", try time(a, "at")), dur: try a.number("dur", or: motion.move), scale: scale.two == nil ? scale.one ?? 0.72 : 1, ease: try ease(a), spin: try a.number("spin", or: 0), named: named, stretch: scale.two, hinge: try Scene.hinge(a), parts: try Scene.beat(a)))
            }
            return .still
        }
        /// A move's or an accent's `color`, and a move's `stroke` and `stroke_width`, for a shape of `kind`; nil
        /// where it gives none. A group has no paint, and an accent only flashes a flat color.
        func readPaint(_ m: Table, shape: Shape?, kind: String, accent: Bool) throws -> Tint? {
            guard let first = (accent ? ["color"] : ["color", "stroke", "stroke_width"]).first(where: { m.has($0) }) else { return nil }
            guard let shape else { throw LivenError("\(m.here(first)): a group draws nothing; give `\(first)` to the shapes in it") }
            let outlined = shape is Outlined
            var tint = Tint()
            if m.has("color") {
                guard try ShapeKinds.kind(kind).keys.contains("color") else { throw LivenError("\(m.here("color")): a `\(kind)` has no `color` to change") }
                let fill = try Fill.read(m, "color", env.style)!
                if case .gradient = fill, accent || !outlined {
                    throw LivenError("\(m.here("color")): \(accent ? "an accent flashes" : "a `\(kind)` takes") a color, not a gradient")
                }
                tint.color = try Ink(fill, env.style)
                if kind == "page", let role = try m.string("color") { tint.dark = rgb(try env.style.dark(role)) }
            }
            for key in ["stroke", "stroke_width"] where m.has(key) && !outlined {
                throw LivenError("\(m.here(key)): a `\(kind)` has no stroke; a shape with an outline has one (`liven shapes`)")
            }
            if let s = try Fill.read(m, "stroke", env.style) { tint.stroke = try Ink(s, env.style) }
            if let w = try m.number("stroke_width") {
                guard w > 0 else { throw LivenError("\(m.here("stroke_width")) is more than 0: the stroke's width in pixels") }
                tint.strokeWidth = w
            }
            return tint
        }
        /// A thing's `travel` uses as its moves were read, each worked out into its acts: what `readAccents`, which
        /// runs after `readMoves` for the same thing, takes a travel move's added accents from.
        var traveled: [(table: Table, named: MoveUse)] = []
        /// `aspect` is the shape's, for a `size` of one number; a group has no size, shape or place in a stagger.
        /// `base` is the address of what the moves are on; nil for a shape a cast member file holds. `path` is the shape where
        /// it is a `path`, whose moves may give `d`: each morphs from the outline the one before it left. `track`
        /// gives the named `path` shape an `along` names, and nil for a value that is no shape's `id`. `shape` and `kind`
        /// are the shape's, whose paint a move may change.
        /// `x` and `y` are where the thing rests, which a `travel` move's trip is measured from where no earlier
        /// move has taken it elsewhere.
        func readMoves(_ s: Table, x: Double, y: Double, aspect: Double?, group: Bool, base: SceneFile.Address?, path: PathShape? = nil, shape: Shape? = nil, kind: String = "", track: (String, String) throws -> Along?) throws -> [Move] {
            var moves: [Move] = []
            traveled = []
            func read(_ m: Table, address: SceneFile.Address?, named: MoveUse?) throws {
                try m.only((group ? ["at", "dur", "to", "scale", "tilt", "skew", "opacity", "fade", "gone", "arc", "spin", "ease", "along", "orient"] : ["at", "stagger", "dur", "to", "size", "scale", "tilt", "skew", "opacity", "morph", "fade", "gone", "arc", "spin", "ease", "d", "along", "orient"]) + ["color", "stroke", "stroke_width", "depth"] + (group ? ["turn", "travel"] : []))
                let tint = try readPaint(m, shape: group ? nil : shape, kind: kind, accent: false)
                let opacity = try Scene.opacity(m)
                if opacity != nil, m.has("fade") {
                    throw LivenError("\(m.here("fade")) beside `opacity`: a move fades out to nothing or arrives at an opacity, not both")
                }
                var along: Along?
                let orient = try m.bool("orient")
                if let v = try m.string("along") {
                    for k in ["to", "arc"] where m.has(k) {
                        throw LivenError("\(m.here("along")) beside `\(k)`: a move along a path ends where the path does")
                    }
                    if let named = try track(v, m.here("along")) {
                        along = named
                    } else {
                        let data: PathData
                        do { data = try PathData(parsing: v) } catch let e as PathData.ParseError {
                            if !v.isEmpty, v.allSatisfy({ $0.isLetter || $0.isNumber || $0 == "-" || $0 == "_" }) {
                                throw LivenError("\(m.here("along")) names `\(v)`, which no shape's `id` is: `along` is path data or the `id` of a `path`")
                            }
                            throw LivenError("\(m.here("along")): \(e)")
                        }
                        // Laid from where the thing stands as the move starts: its first point at the origin.
                        let start = data.subpaths.first?.start ?? .zero
                        var shift = CGAffineTransform(translationX: -start.x, y: -start.y)
                        let measure = PathMeasure(data.cgPath().copy(using: &shift) ?? data.cgPath())
                        guard measure.length > 0 else { throw LivenError("\(m.here("along")) has no length to travel") }
                        along = .data(measure)
                    }
                } else if orient {
                    throw LivenError("\(m.here("orient")) turns the thing with the path it travels along: give `along`")
                }
                var dTarget: PathData?
                if let d = try m.string("d") {
                    guard path != nil else { throw LivenError("\(m.here("d")): only a `path` has an outline to morph; this is a `\(try s.string("kind") ?? "")`") }
                    do { dTarget = try PathData(parsing: d) } catch let e as PathData.ParseError { throw LivenError("\(m.here("d")): \(e)") }
                }
                var size = try m.numbers("size", count: [1, 2])
                if let one = size, one.count == 1 { size = [one[0], one[0] * (aspect ?? 1)] }
                let scale = try Scene.scale(m, group: group)
                moves.append(Move(
                    at: try m.require("at", try time(m, "at")), stagger: try m.number("stagger", or: 0), dur: try m.number("dur", or: motion.move),
                    to: try m.numbers("to", count: [2]), size: size, scale: scale.one,
                    tilt: try m.number("tilt", or: 0), morph: try m.bool("morph"), fade: try m.number("fade"), gone: try m.bool("gone"), opacity: opacity, tint: tint, skew: try Scene.skew(m), stretch: scale.two, arc: try m.number("arc", or: 0), spin: try m.number("spin", or: 0), ease: try ease(m), along: along, orient: orient,
                    address: address, dTarget: dTarget, path: m.path))
                moves[moves.count - 1].depth = try m.number("depth")
                if group { moves[moves.count - 1].turn = try Scene.readTurn(m) }
                if group { moves[moves.count - 1].travel = try m.number("travel") }
                moves[moves.count - 1].named = named
            }
            for (k, m) in try s.tables("move").enumerated() {
                try read(m, address: base.map { SceneFile.Address($0.steps + [.key("move")] + (m.path.hasSuffix("]") ? [.index(k)] : [])) }, named: nil)
            }
            // A `travel` is a named move's use, one or a list, but on a use that rides a route a number: how far
            // along the route it stands, as it always was.
            let uses: [(Any, Int?)]
            switch s.values["travel"] {
            case nil: uses = []
            case let n? where group && Table.double(n) != nil: uses = []
            case let list as [Any]: uses = list.enumerated().map { ($1, $0) }
            case let one?: uses = [(one, nil)]
            }
            // In the order of their times, so that each trip starts where the one before it ended.
            let timed = try uses.map { use, index -> (use: Any, index: Int?, at: Double) in
                let here = (s.path.isEmpty ? "travel" : "\(s.path).travel") + (index.map { "[\($0)]" } ?? "")
                return (use, index, try time(Table(use as? [String: Any] ?? [:], path: here), "at") ?? 0)
            }
            for (use, index, at) in timed.enumerated().sorted(by: { ($0.element.at, $0.offset) < ($1.element.at, $1.offset) }).map(\.element) {
                let here = (s.path.isEmpty ? "travel" : "\(s.path).travel") + (index.map { "[\($0)]" } ?? "")
                let u = Table(use as? [String: Any] ?? [:], path: here)
                guard let to = try u.numbers("to", count: [2]) else {
                    let name = (use as? String) ?? ((use as? [String: Any])?["move"] as? String) ?? "…"
                    throw LivenError("`\(here)` needs `to`, the place the trip ends: `travel = { move = \"\(name)\", to = [x, y] }`")
                }
                // Where it stands as the trip starts: its rest, or where the last move before it left it.
                var start = [x, y]
                for m in moves where m.at < at {
                    if let to = m.to {
                        start = to
                    } else if case .data(let measure)? = m.along {
                        let end = measure.locate(measure.length).point
                        start = [start[0] + Double(end.x), start[1] + Double(end.y)]
                    }
                }
                let (t, named) = try expand(use, key: "travel", index: index, in: s, base: base, trip: (to, start))
                traveled.append((t, named))
                let made = moves.count
                try read(try t.require("move", try t.table("move")), address: named.address, named: named)
                // Among the moves in the order of their times, which is the order each starts from the one before.
                let m = moves.remove(at: made)
                moves.insert(m, at: moves.firstIndex { $0.at > m.at } ?? moves.count)
            }
            return moves
        }
        /// One accent or a list of them, each written out or a named move's use; a group's take no `stagger`.
        func readAccents(_ s: Table, group: Bool, base: SceneFile.Address?, shape: Shape? = nil, kind: String = "") throws -> [Accent] {
            var accents: [Accent] = []
            // Each entry with its place in the file's list (nil for one written alone), and the move it is from.
            var entries: [(Table, SceneFile.Address?, MoveUse?)] = []
            let written: [(Any, Int?)]
            switch s.values["accent"] {
            case nil: written = []
            case let list as [Any]: written = list.enumerated().map { ($1, $0) }
            case let one?: written = [(one, nil)]
            }
            for (value, index) in written {
                let address = base.map { SceneFile.Address($0.steps + [.key("accent")] + (index.map { [.index($0)] } ?? [])) }
                if value is String || (value as? [String: Any])?["move"] != nil {
                    let (t, named) = try expand(value, key: "accent", index: index, in: s, base: base)
                    for c in try t.tables("accent") { entries.append((c, address, named)) }
                } else if let d = value as? [String: Any] {
                    entries.append((Table(d, path: (s.path.isEmpty ? "accent" : "\(s.path).accent") + (index.map { "[\($0)]" } ?? "")), address, nil))
                } else {
                    throw LivenError("\(s.here("accent")) must be a table, a move's name, or a list of them")
                }
            }
            // The accents a move to enter, leave or travel writes beside its act.
            for key in ["enter", "leave"] {
                guard let use = s.values[key], let name = (use as? String) ?? ((use as? [String: Any])?["move"] as? String),
                      try env.catalog.move(named: name)?.addsAccents == true else { continue }
                let (t, named) = try expand(use, key: key, index: nil, in: s, base: base)
                for c in try t.tables("accent") { entries.append((c, named.address, named)) }
            }
            for (t, named) in traveled {
                for c in try t.tables("accent") { entries.append((c, named.address, named)) }
            }
            for (c, address, named) in entries {
                try c.only((group ? ["at"] : ["at", "stagger"]) + ["dur", "scale", "by", "tilt", "fade", "color", "wave", "count", "decay", "ease"])
                let wave = try c.string("wave") ?? "bump"
                guard ["bump", "swing"].contains(wave) else { throw LivenError("\(c.here("wave")) is bump or swing, not `\(wave)`") }
                let count = try c.number("count", or: 1)
                guard count == count.rounded(), (1...100).contains(count) else { throw LivenError("\(c.here("count")) is a whole number from 1 to 100") }
                let scale = try Scene.scale(c, group: group)
                let accent = Accent(
                    at: try c.require("at", try time(c, "at")), stagger: try c.number("stagger", or: 0), dur: try c.number("dur", or: motion.move),
                    scale: scale.one ?? 1, by: try c.numbers("by", count: [2]) ?? [0, 0], tilt: try c.number("tilt", or: 0), fade: try c.number("fade", or: 0),
                    swing: wave == "swing", count: Int(count), decay: try c.bool("decay"), ease: try ease(c), stretch: scale.two == [1, 1] && named != nil ? nil : scale.two,
                    color: try readPaint(c, shape: group ? nil : shape, kind: kind, accent: true), address: address, named: named)
                guard accent.scale != 1 || accent.stretch != nil || accent.by != [0, 0] || accent.tilt != 0 || accent.fade != 0 || accent.color != nil else {
                    // A move's arithmetic may leave one of its accents nothing to do, as a settle by a material
                    // with no give does: the thing does not make it.
                    if named != nil { continue }
                    throw LivenError("\(c.path): an accent changes at least one of scale, by, tilt, fade, color")
                }
                accents.append(accent)
            }
            return accents
        }
        /// Whether `key` (`enter` or `leave`) is a use of a move that becomes a `draw`, which `readDraws` reads.
        func drawUse(_ s: Table, _ key: String) throws -> Bool {
            guard let use = s.values[key], let name = (use as? String) ?? ((use as? [String: Any])?["move"] as? String) else { return false }
            return try env.catalog.move(named: name)?.act == "draw"
        }
        /// A shape's `draw`s, one table or a list, and the draw an `enter` or `leave` move makes. Each trims the
        /// stroke, so a shape with no outline or no stroke is refused.
        func readDraws(_ s: Table, shape: Shape, kind: String, base: SceneFile.Address?, traced: Bool = false) throws -> [Draw] {
            // Each entry with the key it is under, its address, and the move it is from.
            var entries: [(Table, String, SceneFile.Address?, MoveUse?)] = []
            let written: [(Any, Int?)]
            switch s.values["draw"] {
            case nil: written = []
            case let list as [Any]: written = list.enumerated().map { ($1, $0) }
            case let one?: written = [(one, nil)]
            }
            let worked = s.written["draw"]
            for (value, index) in written {
                guard let d = value as? [String: Any] else { throw LivenError("\(s.here("draw")) must be a table or a list of them") }
                let address = base.map { SceneFile.Address($0.steps + [.key("draw")] + (index.map { [.index($0)] } ?? [])) }
                // What was written where a formula gave a value, so a refusal can quote it.
                let w: [String: Any]?
                if let index { w = (worked as? [Any]).flatMap { index < $0.count ? $0[index] as? [String: Any] : nil } } else { w = worked as? [String: Any] }
                entries.append((Table(d, path: (s.path.isEmpty ? "draw" : "\(s.path).draw") + (index.map { "[\($0)]" } ?? ""), written: w ?? [:]), "draw", address, nil))
            }
            for key in ["enter", "leave"] where try drawUse(s, key) {
                let (t, named) = try expand(s.values[key]!, key: key, index: nil, in: s, base: base)
                entries.append((try t.require("draw", try t.table("draw")), key, base.map { SceneFile.Address($0.steps + [.key(key)]) }, named))
            }
            guard let key = entries.first?.1 else { return [] }
            guard let outlined = shape as? Outlined else {
                throw LivenError("\(s.here(key)): a `\(kind)` has no outline to draw; a shape with an outline has one (`liven shapes`)")
            }
            // Text needs no stroke to be drawn: a `draw` writes its letters on and fills each as it is finished.
            // Nor does a shape a `trace` names: its draw times what is shown under its line, stroke or none.
            guard outlined.paint.stroke != nil || shape is Word || traced else {
                throw LivenError("\(s.here(key)) draws the stroke, and this `\(kind)` has none: give it `stroke`, or `fill = false` for its outline in `ink`")
            }
            let draws = try entries.map { c, _, address, named in
                try c.only(["at", "stagger", "dur", "from", "to", "ease", "pen"])
                var hand = false
                if let pen = try c.string("pen") {
                    guard shape is Word else {
                        throw LivenError("\(c.here("pen")): a `\(kind)` has no letters to write by hand; `pen = \"hand\"` is for a `text`")
                    }
                    guard pen == "hand" else { throw LivenError("\(c.here("pen")) is `hand`: the letters written as a hand would") }
                    hand = true
                }
                let dur = try c.number("dur", or: motion.move)
                guard dur > 0 else { throw LivenError("\(c.here("dur")) is more than 0: its seconds") }
                let from = try c.number("from", or: 0), to = try c.number("to", or: 1)
                for (k, v) in [("from", from), ("to", to)] where !(0...1).contains(v) {
                    throw LivenError("\(c.here(k)) is a share of the outline's length, from 0 at its start to 1 at its end")
                }
                guard from != to else { throw LivenError("`\(c.path)`: `from` and `to` are the same, so the draw changes nothing") }
                return Draw(at: try c.require("at", try time(c, "at")), stagger: try c.number("stagger", or: 0), dur: dur, from: from, to: to,
                            ease: try ease(c), hand: hand, address: address, named: named)
            }
            if draws.contains(where: \.hand), !draws.allSatisfy(\.hand) {
                throw LivenError("\(s.here(key)): a text is written by hand in every `draw` or in none; give each `pen = \"hand\"`, or none")
            }
            return draws
        }
        func readExit(_ s: Table, group: Bool, base: SceneFile.Address?) throws -> Exit? {
            var s = s
            var named: MoveUse?
            if let use = s.values["leave"] {
                if s.has("exit") { throw LivenError("\(s.here("leave")) and \(s.here("exit")) are both here: a thing leaves one way") }
                (s, named) = try expand(use, key: "leave", index: nil, in: s, base: base)
            }
            guard let e = try s.table("exit") else { return nil }
            try e.only(["at", "dur", "by", "fade", "ease", "scale", "spin", "arc", "hinge", "parts"])
            let scale = try Scene.scale(e, group: group)
            return Exit(at: try e.require("at", try time(e, "at")), dur: try e.number("dur", or: motion.flight), by: try e.numbers("by", count: [2]) ?? [0, 0], fade: try e.bool("fade", or: true), ease: try ease(e), scale: scale.one ?? 1, spin: try e.number("spin", or: 0), named: named, stretch: scale.two, arc: try e.number("arc", or: 0), hinge: try Scene.hinge(e), parts: try Scene.beat(e))
        }
        func readBlink(_ s: Table) throws -> Blink? {
            guard let b = try s.table("blink") else { return nil }
            try b.only(["at", "on", "off", "count", "stay"])
            let on = try b.number("on", or: 0.5), off = try b.number("off", or: 0.4), count = try b.number("count", or: 3)
            guard on > 0 else { throw LivenError("\(b.here("on")) is more than 0: the seconds it is lit in each blink") }
            guard off > 0 else { throw LivenError("\(b.here("off")) is more than 0: the seconds it is dark in each blink") }
            guard count >= 1, count == count.rounded(), count <= 10_000 else { throw LivenError("\(b.here("count")) is a whole number, at least 1: how many times it goes dark") }
            return Blink(at: try b.require("at", try time(b, "at")), on: on, off: off, count: Int(count), stay: try b.bool("stay", or: true))
        }
        func readType(_ s: Table, characters: Int?) throws -> TypeOn? {
            guard let y = try s.table("type") else { return nil }
            guard let n = characters else { throw LivenError("\(s.here("type")): only a `text` shape can `type`") }
            try y.only(["at", "cps", "dur"])
            if y.has("cps"), y.has("dur") { throw LivenError("\(y.path) takes one of `cps`, `dur`, not both") }
            let at = try y.require("at", try time(y, "at"))
            if let dur = try y.number("dur") {
                guard dur > 0 else { throw LivenError("\(y.here("dur")) is more than 0: the seconds the whole line takes") }
                return TypeOn(at: at, cps: Double(n) / dur)
            }
            let cps = try y.number("cps", or: 20)
            guard cps > 0 else { throw LivenError("\(y.here("cps")) is more than 0: characters a second") }
            return TypeOn(at: at, cps: cps)
        }
        /// `on = "<id>"` or `"<id>.<part>"`: an id has no dot, so the last dot starts the part, and no dot is the box.
        func readOn(_ s: Table) throws -> Scene.On? {
            guard let v = try s.string("on") else { return nil }
            // A set's mark is placed before anything else, the set at rest: in a shot, where everything is in the
            // shot's group, it is the one `on` a thing may say.
            if let dot = v.lastIndex(of: "."), setSprites.contains(String(v[..<dot])) {
                if s.has("corner") { throw LivenError("\(s.here("on")) beside `corner`: with `on`, `at` is an offset from the mark") }
                if let up = try s.string("in"), env.shots?.shotIndex(ofGroup: up) == nil {
                    throw LivenError("\(s.here("on")) beside `in`: `on` places what is in no group; inside a group, `at` is in the group's space")
                }
                return Scene.On(id: String(v[..<dot]), part: String(v[v.index(after: dot)...]), key: s.here("on"))
            }
            if let up = try s.string("in"), env.shots?.shotIndex(ofGroup: up) != nil {
                throw LivenError("\(s.here("on")) stands a thing on an anchor, but a shot's things are in the shot: place it with `at` in the shot's own space")
            }
            if s.has("in") { throw LivenError("\(s.here("on")) beside `in`: `on` places what is in no group; inside a group, `at` is in the group's space") }
            if s.has("corner") { throw LivenError("\(s.here("on")) beside `corner`: with `on`, `at` is an offset from the part's center") }
            guard let dot = v.lastIndex(of: ".") else { return Scene.On(id: v, part: "box", key: s.here("on")) }
            return Scene.On(id: String(v[..<dot]), part: String(v[v.index(after: dot)...]), key: s.here("on"))
        }
    }
}
