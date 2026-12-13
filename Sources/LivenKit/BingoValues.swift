import Foundation

/// Bingo in a file's values: whether a file uses any of it, and the pass that works out every `=` string in the
/// tables it covers before the readers see them, keeping what was written beside the value it gave (`Table.written`)
/// so a reader's refusal can quote the expression.
///
/// A file that holds no `bingo` block, no `each` and no string starting with `=` never enters the pass: its values
/// reach the readers exactly as the reader gave them.
enum BingoValues {
    /// Whether `values` (a scene's or a cast member's top level) uses Bingo at all: a `bingo` block, an `each` on a shape or a
    /// group, or a string anywhere whose first characters past its spaces are `=` (the `==` escape among them).
    static func uses(_ values: [String: Any], catalog: MotionCatalog? = nil, standing: [Any] = []) -> Bool {
        if values["bingo"] != nil { return true }
        // A scene's data is read by name, and its names are checked against the file's, in the pass.
        if values["data"] != nil { return true }
        func repeats(_ any: Any?) -> Bool {
            if let d = any as? [String: Any] {
                if d["each"] != nil { return true }
                return d.values.contains { ($0 as? [String: Any])?["each"] != nil }
            }
            if let a = any as? [Any] { return a.contains { ($0 as? [String: Any])?["each"] != nil } }
            return false
        }
        if repeats(values["shape"]) { return true }
        if let groups = values["group"] as? [String: Any], groups.values.contains(where: { ($0 as? [String: Any])?["each"] != nil }) { return true }
        // A behavior is expanded in the pass, so a shape, cast member use or group that uses one enters it.
        func behaves(_ any: Any?) -> Bool {
            if let d = any as? [String: Any] { return d["behave"] != nil || d.values.contains { ($0 as? [String: Any])?["behave"] != nil } }
            if let a = any as? [Any] { return a.contains { ($0 as? [String: Any])?["behave"] != nil } }
            return false
        }
        if behaves(values["shape"]) { return true }
        if let groups = values["group"] as? [String: Any], groups.values.contains(where: { ($0 as? [String: Any])?["behave"] != nil }) { return true }
        // A named move's carriage is behaviors too, so a thing that uses a move that brings any enters it, and so
        // does a thing that writes a `carriage` of its own, even an empty one: the pass reads the key and takes it off.
        if let catalog {
            func carries(_ any: Any?) -> Bool {
                guard let d = any as? [String: Any] else { return false }
                if d["carriage"] != nil { return true }
                return ((try? catalog.carriage(of: d, at: "", group: false, standing: standing))?.isEmpty == false)
            }
            if let shapes = values["shape"] as? [Any], shapes.contains(where: carries) { return true }
            if carries(values["shape"]) { return true }
            if let groups = values["group"] as? [String: Any], groups.values.contains(where: carries) { return true }
        }
        // A mark's written `scale` is kept as its `frame.scale` in the pass (`markScale`).
        if let shapes = values["shape"] as? [Any], shapes.contains(where: { ($0 as? [String: Any]).map { $0["over"] != nil && $0["scale"] != nil } ?? false }) { return true }
        func formula(_ any: Any) -> Bool {
            if let s = any as? String { return s.drop { $0 == " " || $0 == "\t" }.first == "=" }
            if let d = any as? [String: Any] { return d.values.contains(where: formula) }
            if let a = any as? [Any] { return a.contains(where: formula) }
            return false
        }
        return values.contains { $0.key != "bingo" && formula($0.value) }
    }

    /// A value a formula gave, as a refusal names it: its kind and the value, `a word ('big')`, `a number (3)` or
    /// `a point ([1, 2])`; anything else as `shown` writes it.
    static func given(_ any: Any) -> String {
        if let s = any as? String { return "a word ('\(s)')" }
        if let d = Table.double(any) { return "a number (\(CastMembers.written(d)))" }
        if let a = any as? [Any], a.count == 2, let x = Table.double(a[0]), let y = Table.double(a[1]) {
            return "a point ([\(CastMembers.written(x)), \(CastMembers.written(y))])"
        }
        return shown(any)
    }

    /// Refuses a formula on a key of `values` that names a thing, each written as it stands: `id`, `in`, `on`,
    /// `clip`, `trace` and `cast-member`, each entry of `of`, a move's `along` and a `behave` use's name. The load reads
    /// them before any value is worked out, and the app renames what they name, which it could not do through a
    /// formula. `each` takes a formula that gives a count, so its refusal is `count`'s, of one that gives a word.
    static func literal(_ values: [String: Any], at path: String) throws {
        func refuse(_ v: Any?, _ at: String, _ key: String) throws {
            guard let s = v as? String, isExpression(s) else { return }
            throw LivenError("`\(at)` is `\(s)`: `\(key)` names a thing and is written as it stands, never worked out by a formula")
        }
        for key in ["id", "in", "on", "clip", "trace", "cast", "onto", "floor", "cast-member", "take", "surface"] { try refuse(values[key], "\(path).\(key)", key) }
        if let of = values["of"] as? [Any] {
            for (i, v) in of.enumerated() { try refuse(v, "\(path).of[\(i)]", "of") }
        } else {
            try refuse(values["of"], "\(path).of", "of")
        }
        func moves(_ m: Any?, _ at: String) throws {
            if let t = m as? [String: Any] { try refuse(t["along"], "\(at).along", "along") }
            if let a = m as? [Any] { for (i, t) in a.enumerated() { try moves(t, "\(at)[\(i)]") } }
        }
        try moves(values["move"], "\(path).move")
        func behave(_ b: Any?, _ at: String) throws {
            try refuse(b, at, "behave")
            if let t = b as? [String: Any] { try refuse(t["use"], "\(at).use", "behave") }
            if let a = b as? [Any] { for (i, u) in a.enumerated() { try behave(u, "\(at)[\(i)]") } }
        }
        try behave(values["behave"], "\(path).behave")
    }

    /// Whether `s` is an expression: its first characters past its spaces are `=`, and not `==`.
    static func isExpression(_ s: String) -> Bool {
        let t = s.drop { $0 == " " || $0 == "\t" }
        return t.first == "=" && t.dropFirst().first != "="
    }

    /// A value as a refusal shows it: a string in backticks, a number written out, a list in brackets.
    static func shown(_ any: Any) -> String {
        if let s = any as? String { return "`\(s)`" }
        if let a = any as? [Any] { return "[" + a.map { a in (a as? String).map { "\"\($0)\"" } ?? shown(a) }.joined(separator: ", ") + "]" }
        if let d = Table.double(any) { return CastMembers.written(d) }
        return CastMembers.written(any)
    }

    /// Whether a `hide` that is a formula leaves its thing out: nil where `value` is no formula (a plain `true` or
    /// `false` is the eye's, read as it always was), true where it gives a number other than 0 and false for 0.
    /// Worked out before anything else of the thing, in the scope its other values would be worked out in.
    static func hidden(_ value: Any?, at path: String, in scope: Bingo.Scope) throws -> Bool? {
        guard let s = value as? String, isExpression(s) else { return nil }
        let (worked, _) = try evaluate(s, at: path, in: scope)
        guard !(worked is String), !(worked is [Any]), let d = Table.double(worked) else {
            throw LivenError("`\(path)` is `\(s)`: a formula's `hide` gives a number, 0 to show the thing and any other to leave it out, not \(worked is [Any] ? "a point" : "a word")")
        }
        return d != 0
    }

    /// `value` with every expression in it worked out in `scope`, and what was written where it held one: for a
    /// string or a list of values, the value as written; for a table or a list of tables, the same tree of what
    /// was written inside it. Nil where it held no expression. `path` is where it is written, for a refusal.
    static func evaluate(_ value: Any, at path: String, in scope: Bingo.Scope) throws -> (value: Any, written: Any?) {
        if let d = value as? [String: Any] {
            var out: [String: Any] = [:], written: [String: Any] = [:]
            for (k, v) in d {
                let (worked, w) = try evaluate(v, at: "\(path).\(k)", in: scope)
                out[k] = worked
                if let w { written[k] = w }
            }
            return (out, written.isEmpty ? nil : written)
        }
        if let a = value as? [Any] {
            var out: [Any] = [], inner: [Any?] = []
            for (i, v) in a.enumerated() {
                let (worked, w) = try evaluate(v, at: "\(path)[\(i)]", in: scope)
                out.append(worked)
                inner.append(w)
            }
            guard inner.contains(where: { $0 != nil }) else { return (out, nil) }
            // A list of tables keeps a tree per table; a list of values keeps itself as written.
            if a.allSatisfy({ $0 is [String: Any] }) { return (out, inner.map { $0 ?? [String: Any]() }) }
            return (out, a)
        }
        guard let s = value as? String else { return (value, nil) }
        let t = s.drop { $0 == " " || $0 == "\t" }
        guard t.first == "=" else { return (s, nil) }
        // `==` escapes a text that begins with `=`: the string, with one `=` dropped.
        if t.dropFirst().first == "=" { return (String(s[..<t.startIndex]) + String(t.dropFirst()), nil) }
        do {
            let worked = try Bingo.evaluate(s, in: scope)
            if case .transform = worked {
                throw Bingo.Failure(offset: 0, expected: "a value a key takes, not a transform: a transform moves a point by `moved(m, p)` and is taken by no key")
            }
            return (worked.tomlValue, s)
        } catch let failure as Bingo.Failure {
            let copy = scope.each.map { " (copy \($0.i + 1) of \($0.n), i = \($0.i))" } ?? ""
            // A frame name outside `frame` says which key under `frame` it is written on instead.
            var failure = failure
            if failure.expected.hasSuffix("written under `frame`"), let key = path.split(separator: ".").last, Scene.frameKeys.contains(String(key)) {
                failure = Bingo.Failure(offset: failure.offset, expected: failure.expected + ", as `frame.\(key)`")
            }
            throw LivenError("`\(path)` is `\(s)`: \(failure)\(copy)")
        }
    }

    /// A shape's or group's `frame`, taken out of `values` and put back as a table of chains of `Bingo.Kept` formulas,
    /// each with the scope it is read in and the names its copy renames: worked out in each frame, not here. A key's
    /// chain is the links already kept for it (a behavior's), then the file's own formula last. A value under `frame`
    /// that is no formula is refused, a list the file writes itself among them: a thing has one formula per key.
    /// Which keys it may have is the scene's to say.
    static func keepFrame(_ values: inout [String: Any], at path: String, in scope: Bingo.Scope, renames: [String: String] = [:]) throws {
        if values["kind"] != nil, values["over"] != nil, values["scale"] != nil { try markScale(&values, at: path) }
        guard let raw = values["frame"] else { return }
        guard let table = raw as? [String: Any] else {
            throw LivenError("`\(path).frame` is \(shown(raw)): it is a table of formulas worked out in each frame, as `frame = { at = \"= pose + [0, t * 10]\" }`")
        }
        var kept: [String: Any] = [:]
        for (k, v) in table {
            // Links already kept, as a behavior's are, stand first; anything else in a list is the file's own writing.
            var chain: [Bingo.Kept] = []
            var own: Any? = v
            if let list = v as? [Any], list.contains(where: { $0 is Bingo.Kept }) {
                chain = list.compactMap { $0 as? Bingo.Kept }
                let rest = list.filter { !($0 is Bingo.Kept) }
                guard rest.count <= 1 else {
                    throw LivenError("`\(path).frame.\(k)` is \(shown(rest)): a value under `frame` is a formula, written `= …`, worked out in each frame")
                }
                own = rest.first
            }
            if let link = own as? Bingo.Kept {
                chain.append(link)
            } else if let own {
                guard let s = own as? String, isExpression(s) else {
                    throw LivenError("`\(path).frame.\(k)` is \(shown(own)): a value under `frame` is a formula, written `= …`, worked out in each frame")
                }
                do {
                    chain.append(try Bingo.Kept(text: s, scope: scope, path: "\(path).frame.\(k)", renames: renames))
                } catch let failure as Bingo.Failure {
                    throw LivenError("`\(path).frame.\(k)` is `\(s)`: \(failure)")
                }
            }
            kept[k] = chain
        }
        values["frame"] = kept
    }

    /// A mark's written `scale`, read as `frame.scale` is: moved into its `frame` as the formula of its value, which
    /// it then is in every frame. Only a mark, flat art laid on a form by `over`, takes one; the scene refuses a
    /// written `scale` on any other shape.
    static func markScale(_ values: inout [String: Any], at path: String) throws {
        var frame = values["frame"] as? [String: Any] ?? [:]
        if frame["scale"] != nil { throw LivenError("`\(path).scale` stands beside `frame.scale`, which sets it in every frame: write one") }
        let refusal = LivenError("`\(path).scale` is one number or two, `[x, y]`, a negative number flipping its axis")
        let k: [Double]
        if let one = Table.double(values["scale"]) {
            k = [one]
        } else {
            guard let two = values["scale"] as? [Any], two.count == 2 else { throw refusal }
            k = two.compactMap(Table.double)
        }
        guard k.count == ((values["scale"] as? [Any])?.count ?? 1), k.allSatisfy(\.isFinite) else { throw refusal }
        frame["scale"] = k.count == 1 ? "= \(k[0])" : "= [\(k[0]), \(k[1])]"
        values["scale"] = nil
        values["frame"] = frame
    }

    /// A shape's, cast member use's or group's `behave`, taken out of `values` and put on the thing: each use (a name, a table
    /// with `use`, or a list of them, applied in order) expanded by the scene's catalog in the thing's `scope`. Under
    /// `frame`, each key becomes the uses' formulas in order with the thing's own last; `physics` is merged table by
    /// table, later uses over earlier and the thing's own over all, so `collide`, `flock`, `state` and `step` keep the
    /// keys a later layer did not write, except that springs are joined (at most 8), each whole; a `physics` on the
    /// thing that is no table is refused; and `echo` is the thing's own, else the last use's that has one. Each
    /// behavior's file is added to what the drawing was made from.
    ///
    /// `sharedProgram` gives the shared names and `listSource` takes each behavior's file, the drawing's own
    /// (`env.sharedProgram()` and an append to `env.sources` where not already there) unless the caller gives its
    /// own, as a cast member's use worked out off the calling thread does, which records both for the merge.
    ///
    /// A use of a behavior that moves a sprite's parts (`parts = true`) is taken out of a sprite's list and written,
    /// as written, under `"#parts"`, for `CastMembers.expand` to hand to each part of its member, which gives them
    /// here as `handed`, after the part's own; on anything that is no sprite it is refused. A use's `during` window
    /// is set on each of its links, and the physics a `material` param's default filled is listed under the merged
    /// table's `"#fallback"` unless a later layer writes it, for `Physics.read` to leave out of what was written.
    /// The private key a sprite's table carries the uses of behaviors that move its parts under, as written, from the
    /// movie's pass to `CastMembers.expand`, which takes it off.
    static let partsKey = "#parts"
    /// The private key of a merged `physics` that lists the places a `material` param's default filled, which
    /// `Physics.read` takes off and leaves out of what the thing wrote.
    static let fallbackKey = "#fallback"
    /// The private key of a use a sprite hands its parts that one of its named moves carried: the move's use.
    static let carrierKey = "#carrier"

    static func keepBehaviors(_ values: inout [String: Any], at path: String, in scope: Bingo.Scope, renames: [String: String] = [:],
                              env: Env, beats: [String: Double], group: Bool, handed: [Any] = [],
                              sharedProgram: (() throws -> Bingo.Program)? = nil, listSource: ((URL) -> Void)? = nil) throws {
        for k in [partsKey, fallbackKey] where values[k] != nil { throw LivenError("`\(path).\(k)` is not a key here") }
        // The carriage its named moves bring, each tied to the use that brought it: the thing's own where it writes
        // one, else its move's and its style's.
        if let own = values["carriage"] {
            try env.behaviorCatalog.checkCarriage(try Move.carriageList(own, at: "`\(path).carriage`"), at: path)
        }
        let carried = try env.catalog.carriage(of: values, at: path, group: group, standing: env.standing)
        values["carriage"] = nil
        guard values["behave"] != nil || !handed.isEmpty || !carried.isEmpty else { return }
        let raw = values["behave"] ?? []
        values["behave"] = nil
        var uses: [(use: Any, path: String, carrier: String?)]
        if let list = raw as? [Any] {
            uses = list.enumerated().map { ($1, "\(path).behave[\($0)]", nil) }
        } else if raw is String || raw is [String: Any] {
            uses = [(raw, "\(path).behave", nil)]
        } else {
            throw LivenError("`\(path).behave` is \(shown(raw)): it is a behavior's name, a table with `use`, or a list of them")
        }
        uses += carried.map { ($0.use, "\(path).behave (carried by \($0.tag))", $0.tag) }
        // A use that moves a sprite's parts is the sprite's member's to hand on.
        var toParts: [Any] = []
        uses = try uses.filter { use, at, carrier in
            let name = (use as? String) ?? ((use as? [String: Any])?["use"] as? String)
            guard let name, let b = try? env.behaviorCatalog.behavior(named: name), b.parts else { return true }
            guard values["cast-member"] != nil else {
                // A move is used on any thing: its carriage of a sprite's parts is nothing to a thing with none.
                if carrier != nil { return false }
                throw LivenError("`\(at)` (\(name)) moves a sprite's parts: put it on a sprite, a use of a cast member")
            }
            toParts.append(carrier.map { [carrierKey: $0, "carried": use] as [String: Any] } ?? use)
            if let source = b.source {
                if let listSource { listSource(source) } else if !env.sources.contains(source) { env.sources.append(source) }
            }
            return false
        }
        if !toParts.isEmpty { values[partsKey] = toParts }
        uses += handed.enumerated().map { k, h in
            // A use its sprite's move carried keeps the tie to that move's use, whose acts are the sprite's.
            if let d = h as? [String: Any], let tag = d[carrierKey] as? String, let use = d["carried"] { return (use, "\(path).behave (handed by its sprite)[\(k)]", tag) }
            return (h, "\(path).behave (handed by its sprite)[\(k)]", nil)
        }
        let shared = try sharedProgram?() ?? env.sharedProgram()
        var links: [String: [Bingo.Kept]] = [:]
        var physics: [[String: Any]] = []
        var fallbacks: [Set<String>] = []
        var echo: [String: Any]?
        for (use, at, carrier) in uses {
            let e = try env.behaviorCatalog.expand(use, at: at, thing: scope, shared: shared, beats: beats, env: env, group: group, renames: renames)
            for key in Scene.frameKeys {
                guard var k = e.frame[key] else { continue }
                k.window = e.window
                k.carrier = carrier
                if carrier != nil { k.carriage = (use as? String) ?? (use as? [String: Any])?["use"] as? String }
                links[key, default: []].append(k)
            }
            if let p = e.physics { physics.append(p); fallbacks.append(e.fallbacks) }
            if let e = e.echo { echo = e }
            if let source = e.source {
                if let listSource { listSource(source) } else if !env.sources.contains(source) { env.sources.append(source) }
            }
        }
        // A `frame` that is no table is left as written, for `keepFrame` to refuse.
        if !links.isEmpty, values["frame"] == nil || values["frame"] is [String: Any] {
            var frame = values["frame"] as? [String: Any] ?? [:]
            for (key, chain) in links {
                if let own = frame[key] {
                    if own is [Any] {
                        throw LivenError("`\(path).frame.\(key)` is \(shown(own)): a value under `frame` is a formula, written `= …`, worked out in each frame")
                    }
                    frame[key] = chain + [own]
                } else {
                    frame[key] = chain
                }
            }
            values["frame"] = frame
        }
        if !physics.isEmpty {
            if let own = values["physics"] {
                guard let table = own as? [String: Any] else {
                    throw LivenError("`\(path).physics` is \(shown(own)): it is a table, as `physics = { from = 0, collide = { bounce = 0.9 } }`, merged over what its behaviors give")
                }
                physics.append(table)
                fallbacks.append([])
            }
            /// `more` over `have`, table by table: a key both write as a table keeps the keys `more` did not write.
            func merge(_ have: [String: Any], _ more: [String: Any]) -> [String: Any] {
                var out = have
                for (k, v) in more {
                    if let a = out[k] as? [String: Any], let b = v as? [String: Any] { out[k] = merge(a, b) } else { out[k] = v }
                }
                return out
            }
            var merged: [String: Any] = [:]
            var springs: [Any] = []
            // The places a `material` param's default filled, less each a later layer writes.
            var fallback: Set<String> = []
            for (layer, filled) in zip(physics, fallbacks) {
                for place in fallback {
                    let steps = place.split(separator: ".").map(String.init)
                    var at: Any? = layer
                    for s in steps { at = (at as? [String: Any])?[s] }
                    if at != nil { fallback.remove(place) }
                }
                fallback.formUnion(filled)
                var rest = layer
                if let v = rest.removeValue(forKey: "spring") { springs += (v as? [Any]) ?? [v] }
                merged = merge(merged, rest)
            }
            if !springs.isEmpty {
                guard springs.count <= 8 else {
                    throw LivenError("`\(path).behave`: its behaviors and its own `physics` give \(springs.count) springs: a thing has at most 8")
                }
                merged["spring"] = springs
            }
            if !fallback.isEmpty { merged[fallbackKey] = fallback.sorted() }
            values["physics"] = merged
        }
        if values["echo"] == nil, let echo { values["echo"] = echo }
    }

    /// `kept`, refused where it reads a param its use moves in time: a `step` or `clock` formula does not read one,
    /// and is refused when the movie is read rather than when it is first worked out.
    static func unmoving(_ kept: Bingo.Kept) throws -> Bingo.Kept {
        if let p = kept.params.sorted().first {
            throw LivenError("`\(kept.path)` is `\(kept.text)`: `$\(p)` is a param this use moves in time, and a `step` or `clock` formula does not read one")
        }
        return kept
    }

    /// A cast member use's `with` values written as formulas that read the time, each kept as a `Bingo.Kept` in the
    /// movie's scope to be worked out in each frame: the param moves in time. A formula that reads no time is left
    /// to be worked out once, as any value is. A param's formula reads what a `frame` formula reads but `pose`,
    /// `place`, a moment and the body readers.
    static func keepWith(_ values: inout [String: Any], at path: String, in scope: Bingo.Scope, renames: [String: String] = [:]) throws {
        guard values["cast-member"] != nil, var with = values["with"] as? [String: Any] else { return }
        var changed = false
        for (k, v) in with {
            guard let s = v as? String, isExpression(s) else { continue }
            let place = "\(path).with.\(k)"
            let kept: Bingo.Kept
            do {
                kept = try Bingo.Kept(text: s, scope: scope, path: place, renames: renames)
            } catch let failure as Bingo.Failure {
                throw LivenError("`\(place)` is `\(s)`: \(failure)")
            }
            if kept.still { continue }
            var names = Set<String>(), calls = Set<String>()
            kept.expression.references(names: &names, calls: &calls)
            let travel: [String] = names.contains("travel") && scope.program.lets["travel"] == nil ? ["travel"] : []
            let banned = (kept.readsPose ? ["pose"] : []) + (kept.readsPlace ? ["place"] : []) + travel
                + (kept.readsMoment ? ["ago", "at_time"].filter(calls.contains) : [])
                + ["vel", "world_vel", "hit", "overlaps", "impact", "squash", "stretch"].filter { calls.contains($0) && scope.program.functions[$0] == nil }
            if let name = banned.first {
                throw LivenError("`\(place)` is `\(s)`: a param's formula reads `t`, the movie's names and the readers, not `\(name)`")
            }
            if kept.readsMoment {
                throw LivenError("`\(place)` is `\(s)`: a param's formula reads `t`, the movie's names and the readers, not `ago` or `at_time`")
            }
            with[k] = kept
            changed = true
        }
        if changed { values["with"] = with }
    }

    /// A group's or cast member use's `clock` written as a formula, kept as a `Bingo.Kept` as `keepFrame` keeps `frame`:
    /// worked out in each frame, not here. A table `clock` is left for the ordinary pass, so its `start` may be a
    /// formula worked out once per copy.
    static func keepClock(_ values: inout [String: Any], at path: String, in scope: Bingo.Scope, renames: [String: String] = [:]) throws {
        guard let s = values["clock"] as? String, isExpression(s) else { return }
        do {
            values["clock"] = try unmoving(Bingo.Kept(text: s, scope: scope, path: "\(path).clock", renames: renames))
        } catch let failure as Bingo.Failure {
            throw LivenError("`\(path).clock` is `\(s)`: \(failure)")
        }
    }

    /// A shape's or group's `physics.step`, taken out of `values` and put back as a table of `Bingo.Kept` formulas
    /// as `keepFrame` keeps `frame`: worked out at each step of the simulation, not here. A value under `step` that
    /// is no formula is refused, and so is a `physics.state` name the file's own `let` or `fn` already takes.
    static func keepStep(_ values: inout [String: Any], at path: String, in scope: Bingo.Scope, renames: [String: String] = [:]) throws {
        guard var physics = values["physics"] as? [String: Any] else { return }
        if let state = physics["state"] as? [String: Any] {
            for name in state.keys.sorted() where scope.program.lets[name] != nil || scope.program.functions[name] != nil {
                throw LivenError("`\(path).physics.state.\(name)`: `\(name)` is the file's own `\(scope.program.lets[name] != nil ? "let" : "fn")`, so a state value cannot take it")
            }
        }
        guard let raw = physics["step"] else { return }
        guard let table = raw as? [String: Any] else {
            throw LivenError("`\(path).physics.step` is \(shown(raw)): it is a table of formulas worked out at each step, as `step = { velocity = \"= pose * 0.9\" }`")
        }
        var kept: [String: Any] = [:]
        for (k, v) in table {
            if v is Bingo.Kept { kept[k] = v; continue }
            guard let s = v as? String, isExpression(s) else {
                throw LivenError("`\(path).physics.step.\(k)` is \(shown(v)): a value under `step` is a formula, written `= …`, worked out at each step")
            }
            do {
                kept[k] = try unmoving(Bingo.Kept(text: s, scope: scope, path: "\(path).physics.step.\(k)", renames: renames))
            } catch let failure as Bingo.Failure {
                throw LivenError("`\(path).physics.step.\(k)` is `\(s)`: \(failure)")
            }
        }
        physics["step"] = kept
        values["physics"] = physics
    }

    /// `values` worked out as one table at `path`, with its `written` tree.
    static func table(_ values: [String: Any], at path: String, in scope: Bingo.Scope) throws -> Table {
        let (worked, written) = try evaluate(values, at: path, in: scope)
        return Table(worked as! [String: Any], path: path, written: written as? [String: Any] ?? [:])
    }

    /// The `bingo` block of a file's top level, read: none where it has none, and a refusal where it is not text.
    static func program(_ values: [String: Any], reserved: Set<String>, file: String? = nil, template: Bool = false) throws -> Bingo.Program {
        guard let block = values["bingo"] else { return Bingo.Program() }
        guard let text = block as? String else {
            throw LivenError("\(file.map { "\($0): " } ?? "")`bingo` is text: a string of `let` and `fn` lines, written `\"\"\"…\"\"\"`")
        }
        do {
            return try Bingo.Program(parsing: text, reserved: reserved, source: nil, template: template)
        } catch let e as LivenError {
            throw LivenError("\(file.map { "\($0): " } ?? "")\(e.description)")
        }
    }

    /// A scene read through the pass: its top level with `[beats]`, `end`, `clear` and `[stills]` worked out, and
    /// its shapes and groups with every `each` copied out and every copy's values worked out in its own scope.
    struct Read {
        /// The top level. Its `shape` and `group` are as written: `shapes` and `groups` are what the scene reads.
        var table: Table
        /// The shapes and cast member uses in draw order, each copy at its written entry's place and with its path.
        var shapes: [Table] = []
        /// Beside each of `shapes`, which copy it is of its own `each`; nil for one with none.
        var copies: [SceneLayout.Copy?] = []
        /// The groups by the name the scene knows them by (`ring-2` for a copy), each with its written path.
        var groups: [String: Table] = [:]
        /// Which copy a group is of its own `each`, by that name.
        var groupCopies: [String: SceneLayout.Copy] = [:]
        /// The name the file writes a group under, by the name the scene knows it by, for every group.
        var groupWritten: [String: String] = [:]
        /// The scope the top level is worked out in: the scene's block, its beats and the frame.
        var scope: Bingo.Scope? = nil
        /// The things a `hide` formula left out, each by the name the scene would know it by, with the place of the
        /// formula that left it out: nothing else of them was filled, worked out or read.
        var leftOut: [String: String] = [:]
    }

    /// One `each` makes at most this many copies.
    static let copiesCap = 1_000
    /// One file's pass makes at most this many shapes and groups in all.
    static let tablesCap = 10_000

    /// A file's names: its block, read with the beats' names reserved, with the `shared` names below its own (a
    /// beat's name left out), and its `[beats]` worked out with no beat in scope, as numbers and as written.
    static func beatsAndProgram(_ values: [String: Any], frame: (w: Double, h: Double), shared: Bingo.Program = Bingo.Program()) throws -> (program: Bingo.Program, beats: [String: Double], worked: Any?, written: Any?) {
        let beatTable = values["beats"] as? [String: Any] ?? [:]
        let program = try program(values, reserved: Set(beatTable.keys)).over(shared, leaving: Set(beatTable.keys))
        var beats: [String: Double] = [:]
        guard !beatTable.isEmpty else { return (program, beats, nil, nil) }
        let (worked, w) = try evaluate(beatTable, at: "beats", in: Bingo.Scope(program: program, frame: frame))
        for (k, v) in worked as! [String: Any] { if let d = Table.double(v) { beats[k] = d } }
        return (program, beats, worked, w)
    }

    /// The count an `each` gives, worked out in `scope`, which is the scope outside the copies it makes.
    static func count(_ value: Any, at path: String, in scope: Bingo.Scope) throws -> Int {
        let (worked, _) = try evaluate(value, at: path, in: scope)
        if let s = worked as? String {
            throw LivenError("`\(path)` is \(shown(value)), which gives a word ('\(s)'): `each` names a list as it stands, as `each = \"\(s)\"`, or takes a whole number from 1 up")
        }
        guard let d = Table.double(worked), d.isFinite, d >= 1, d == d.rounded() else {
            throw LivenError("`\(path)` is \(shown(worked)): it is a whole number from 1 up")
        }
        guard d <= Double(copiesCap) else {
            throw LivenError("`\(path)` is \(CastMembers.written(d)): one `each` makes at most 1,000 copies")
        }
        return Int(d)
    }

    /// What an `each` makes: how many copies, and for one over a list, the list and the name it was read by.
    struct Repeat {
        var n: Int
        var list: DataList? = nil
        var name: String? = nil

        /// What the `k`th copy over a list knows, each a TOML value; empty for a count.
        func fields(_ k: Int) -> [String: Any] { list?.fields(at: k) ?? [:] }

        /// What the `k`th copy over a list knows, as the filler takes it, each saying where it came from: the list's
        /// name and `source`, the row and the field. Empty for a count.
        func values(_ k: Int, source: String? = nil) -> [String: Filler.Value] {
            guard let list else { return [:] }
            let named = "`\(name ?? "the list")`" + (source.map { " (\($0))" } ?? "")
            return list.fields(at: k).reduce(into: [:]) { out, f in
                let origin = list.kind == .rows ? "the field `\(f.key)` of row \(k + 1) of \(named)" : "item \(k + 1) of \(named)"
                out[f.key] = .field(f.value, origin: origin, text: list.text(at: k, f.key))
            }
        }

        /// The name the `k`th copy over a list goes by; nil for a count.
        func label(_ k: Int) -> String? { list?.label(at: k) }
    }

    /// What an `each` makes, worked out in `scope`: a string that is no formula names a list in the scope's
    /// `lists`, one copy an item, none for an empty list; a list (what a cast member's `$rows` gives) is read as one;
    /// anything else is a count, as `count(_:at:in:)` reads it.
    static func repeats(_ value: Any, at path: String, in scope: Bingo.Scope) throws -> Repeat {
        if let name = value as? String, !isExpression(name) {
            guard let list = scope.lists[name] else {
                if scope.lists.isEmpty {
                    throw LivenError("`\(path)` is `\(name)`: it is a whole number from 1 up, a formula giving one, or the name of a list under `[data]`, and the movie has none")
                }
                throw LivenError("`\(path)` is `\(name)`, which is no data of the movie (it has: \(scope.lists.keys.sorted().joined(separator: ", ")))")
            }
            return try capped(Repeat(n: list.count, list: list, name: name), at: path)
        }
        if value is [Any] {
            let list = try DataList(array: value, path: path)
            return try capped(Repeat(n: list.count, list: list), at: path)
        }
        return Repeat(n: try count(value, at: path, in: scope))
    }

    private static func capped(_ r: Repeat, at path: String) throws -> Repeat {
        guard r.n <= copiesCap else {
            let what = r.list?.kind == .rows ? "rows" : "items"
            throw LivenError("`\(path)` names `\(r.name ?? "a list")`, which has \(DataList.grouped(r.n)) \(what): one `each` makes at most 1,000 copies")
        }
        return r
    }

    /// `value` with each `$name` in every string, at any depth, filled from `fields` through the one filler: a row's
    /// fields, or `item`. `from` names the lists the fields came from, with their sources, for the refusal of a name
    /// that is none of them.
    static func fill(_ value: Any, fields: [String: Filler.Value], from: [String], at path: String) throws -> Any {
        if let s = value as? String {
            guard s.contains("$") else { return s }
            return try Filler.fill(s, fields, drawn: Filler.drawn(path), missing: { run in
                LivenError("`\(path)` asks for `$\(run)`, which is no field of \(from.joined(separator: " or ")): it has \(fields.keys.sorted().joined(separator: ", ")), and `$$` writes a `$`")
            }, bare: { k, v in Filler.refusedWord(path, s, k, v) })
        }
        if let d = value as? [String: Any] {
            var out: [String: Any] = [:]
            for (k, v) in d { out[k] = try fill(v, fields: fields, from: from, at: path.isEmpty ? k : "\(path).\(k)") }
            return out
        }
        if let a = value as? [Any] {
            return try a.enumerated().map { k, v in try fill(v, fields: fields, from: from, at: "\(path)[\(k)]") }
        }
        return value
    }

    /// A field's value as it reads inside other text: a whole number without `.0`, a point as `[x, y]`.
    static func writtenField(_ value: Any) -> String {
        if let a = value as? [Any], a.count == 2, let x = Table.double(a[0]), let y = Table.double(a[1]) {
            return "[\(CastMembers.written(x)), \(CastMembers.written(y))]"
        }
        return CastMembers.written(value)
    }

    /// A shape's `clip`, `trace`, `of`, moves' `along` and `physics.spring.to` that name an id copied with a group,
    /// named as that copy knows it.
    static func renaming(_ values: inout [String: Any], _ renames: [String: String]) {
        guard !renames.isEmpty else { return }
        func rename(_ v: Any) -> Any { (v as? String).flatMap { renames[$0] } ?? v }
        if let clip = values["clip"] { values["clip"] = rename(clip) }
        if let trace = values["trace"] { values["trace"] = rename(trace) }
        for key in ["cast", "onto", "floor"] { if let v = values[key] { values[key] = rename(v) } }
        if let of = values["of"] as? [Any] { values["of"] = of.map(rename) } else if let one = values["of"] as? String { values["of"] = rename(one) }
        func along(_ m: Any) -> Any {
            guard var t = m as? [String: Any], let a = t["along"] else { return m }
            t["along"] = rename(a)
            return t
        }
        if let m = values["move"] as? [Any] { values["move"] = m.map(along) } else if let m = values["move"] { values["move"] = along(m) }
        if var physics = values["physics"] as? [String: Any], let spring = physics["spring"] {
            physics["spring"] = Physics.renamingSprings(spring, rename)
            values["physics"] = physics
        }
    }

    /// A scene's top-level table with every value [P05] covers worked out: `[beats]` with no beats in scope, then
    /// `end`, `clear`, `[stills]`, every `[state.*]` and `go`, every `[[shape]]` (a cast member's use and its `with` among them, a shape with `like`
    /// merged with its template first) and every `[group.*]`, with the beats, the frame and the scene's block as
    /// names. `size`, `fps`, `style`, `cells`, `choreography` and `[template.*]` are left as written.
    ///
    /// Every `each` is copied out here. A group's copies are `<name>-1` to `<name>-n`, and each copies with it
    /// everything whose `in` names the group, shapes and groups, recursively: in a copy `in` names the group's copy,
    /// an `id` takes the copy's suffix, and a `clip`, an `of` entry and a move's `along` that name an id copied with
    /// the group name that id's copy. A shape's or a use's copies stand at its place in the list, `i` from 0, an
    /// `id` written `<id>-1` to `<id>-n`. A nested `each` suffixes outermost first and gives the `i` and `n` inside
    /// it; an `each` is worked out in the scope outside the copies it makes.
    static func scene(_ t: Table, _ env: Env) throws -> Read {
        var values = t.values
        var written: [String: Any] = [:]
        let frame = (w: env.width, h: env.height)
        let (program, beats, workedBeats, writtenBeats) = try beatsAndProgram(values, frame: frame, shared: try env.sharedProgram())
        if let workedBeats { values["beats"] = workedBeats }
        if let writtenBeats { written["beats"] = writtenBeats }
        let missing: ((String) -> Double?)? = env.alone == nil ? nil : { name in
            env.miss(name)
            return 0
        }
        // A data name is read by the list functions by its name, so no other name may take it.
        for name in env.data.lists.keys.sorted() {
            let taken: String? = Bingo.reserved.contains(name) ? "a name Bingo keeps"
                : program.lets[name] != nil ? "a `let` the movie reads"
                : program.functions[name] != nil ? "a `fn` the movie reads"
                : beats[name] != nil ? "a beat" : nil
            if let taken { throw LivenError("`data.\(name)`: `\(name)` is \(taken)") }
        }
        var scope = Bingo.Scope(program: program, beats: beats, frame: frame, missing: missing, lists: env.data.lists, style: env.style)
        scope.shots = env.shots?.lengths
        scope.light = env.light
        // The block's `let`s that cannot change are worked out once for the whole movie.
        scope = scope.keepingLets()
        for key in ["end", "clear", "stills", "poster", "shutter", "samples", "state", "go"] {
            guard let v = values[key] else { continue }
            let (worked, w) = try evaluate(v, at: key, in: scope)
            values[key] = worked
            if let w { written[key] = w }
        }
        var read = Read(table: Table(values, path: t.path, written: written))
        read.scope = scope
        var made = 0
        func make() throws {
            made += 1
            if made > tablesCap { throw LivenError("the file's `each` makes more than 10,000 shapes and groups: a file makes at most 10,000") }
        }

        // The groups as written, and which written group each is in.
        let top = Table(t.values, path: t.path)
        var writtenGroups: [String: [String: Any]] = [:]
        if let table = try top.table("group") {
            for name in table.values.keys { writtenGroups[name] = try table.require(name, try table.table(name)).values }
        }
        // The shapes as written, a shape's template merged in first, since what it writes is worked out for it: a
        // cast member's use as well, so a template that carries a cast use (a casting) is laid under the use.
        let templates = values["template"] as? [String: Any]
        let entries = try top.tables("shape").enumerated().map { index, entry -> Table in
            // A shape a movie's shot lifted is read, and refused, at its place in the file.
            let raw = env.shots?.trued(shape: entry, at: index) ?? entry
            var d = raw.values
            if let like = d["like"] as? String {
                let named = templates.map { Table($0, path: "template") }
                // A shape's template that is not there is refused where the shape is read. A use is read by its keys,
                // which `like` is not one of, so its template is refused here, in the words a shape's is.
                var base: [String: Any]?
                if d["cast-member"] != nil {
                    base = try Templates.resolve(like, in: named) { LivenError("\(raw.here("like")) names the template `\(like)`, which `[template]` does not have") }
                } else {
                    base = try? Templates.resolve(like, in: named, missing: { LivenError("") })
                }
                if let base {
                    d = deepMerge(base, d)
                    d["like"] = nil
                }
            }
            return Table(d, path: raw.path)
        }
        func parent(_ d: [String: Any], self name: String? = nil) -> String? {
            guard let up = d["in"] as? String, up != name, writtenGroups[up] != nil else { return nil }
            return up
        }
        // The ids and group names copied with each group: everything inside it, at any depth.
        var inside: [String: Set<String>] = [:]
        for (name, g) in writtenGroups {
            var seen: Set<String> = [name]
            var up = parent(g, self: name)
            while let u = up, !seen.contains(u) {
                seen.insert(u)
                inside[u, default: []].insert(name)
                up = parent(writtenGroups[u]!, self: u)
            }
        }
        for e in entries {
            guard let id = e.values["id"] as? String else { continue }
            var seen: Set<String> = []
            var up = parent(e.values)
            while let u = up, !seen.contains(u) {
                seen.insert(u)
                inside[u, default: []].insert(id)
                up = parent(writtenGroups[u]!, self: u)
            }
        }

        /// Where a thing stands among copies: the group copy it is in (nil outside any group the pass copies), the
        /// suffix the copies above it give its id, its scope, and the ids copied with those groups, renamed.
        /// `fields` are what the copies over lists around it know, the innermost winning, and `from` the lists'
        /// names, outermost first.
        /// `namespace` is the movie's shot the thing is in, whose names its formulas read bare.
        struct Context { var group: String?; var suffix = ""; var scope: Bingo.Scope; var renames: [String: String] = [:]; var fields: [String: Filler.Value] = [:]; var from: [String] = []; var namespace: String?; var leftOut = false }
        /// A list named as a refusal names it: `` `team` (from team.csv) ``.
        func named(_ list: String?, or path: String) -> String {
            guard let list else { return "`\(path)`" }
            return "`\(list)`" + (env.data.entries.first { $0.name == list }.map { " (\($0.source.described))" } ?? "")
        }
        let root = Context(group: nil, scope: scope)
        // A shot's root reads its markers in the shot's own time, so its `let`s are kept again, once a shot.
        var shotScopes: [Int: Bingo.Scope] = [:]
        /// A movie's shot's own group stands at the root on its own time: its markers read in the shot's time,
        /// and its things' formulas read the shot's names.
        func rootOf(_ group: String) -> Context {
            guard let shots = env.shots, let k = shots.shotIndex(ofGroup: group) else { return root }
            var c = root
            if let kept = shotScopes[k] {
                c.scope = kept
            } else {
                c.scope.beats = shots.beats(at: "shot.\(shots.shots[k].name)", scene: scope.beats)
                // A shot's things read its light, its own over the movie's.
                c.scope.light = env.light(ofShot: k)
                c.scope = c.scope.keepingLets()
                shotScopes[k] = c.scope
            }
            c.namespace = shots.shots[k].name
            return c
        }

        // Each written group's copies, each with the context its children are read in.
        var contexts: [String: [Context]] = [:]
        var busy: Set<String> = []
        func copies(of name: String) throws -> [Context] {
            if let done = contexts[name] { return done }
            let g = writtenGroups[name]!
            // A circle of groups keeps its `in` as written, for the scene to refuse under its own name.
            let up = busy.contains(name) ? nil : parent(g, self: name)
            busy.insert(name)
            defer { busy.remove(name) }
            let above = try up.map { try copies(of: $0) } ?? [rootOf(name)]
            var out: [Context] = []
            for c in above where !c.leftOut {
                var each: Repeat?
                let path = env.shots?.path(ofGroup: name) ?? "group.\(name)"
                try literal(g, at: path)
                if let v = g["each"] {
                    let filled = c.fields.isEmpty ? v : try fill(v, fields: c.fields, from: c.from, at: "\(path).each")
                    each = try repeats(filled, at: "\(path).each", in: c.scope)
                }
                for k in 0..<(each?.n ?? 1) {
                    var inner = c
                    var copy: SceneLayout.Copy?
                    if let each {
                        inner.suffix += "-\(k + 1)"
                        inner.scope.each = (k, each.n)
                        copy = SceneLayout.Copy(index: k, count: each.n, label: each.label(k))
                        for x in inside[name] ?? [] { inner.renames[x] = x + inner.suffix }
                        if each.list != nil {
                            inner.fields.merge(each.values(k, source: each.name.flatMap { n in env.data.entries.first { $0.name == n }?.source.described })) { $1 }
                            inner.from.append(named(each.name, or: path))
                        }
                    }
                    let known = name + inner.suffix
                    inner.group = known
                    var d = g
                    d["each"] = nil
                    if !inner.fields.isEmpty { d = try fill(d, fields: inner.fields, from: inner.from, at: path) as! [String: Any] }
                    if up != nil { d["in"] = c.group }
                    // A `hide` formula is worked out first: a copy it leaves out is read no further, and nothing in it is read.
                    if let hide = try hidden(d["hide"], at: "\(path).hide", in: inner.scope) {
                        if hide {
                            read.leftOut[known] = "\(path).hide"
                            inner.leftOut = true
                            out.append(inner)
                            continue
                        }
                        d["hide"] = false
                    }
                    try keepBehaviors(&d, at: path, in: inner.scope, renames: c.renames.merging(inner.renames) { $1 }, env: env, beats: inner.scope.beats, group: true)
                    renaming(&d, c.renames.merging(inner.renames) { $1 })
                    try make()
                    try keepFrame(&d, at: path, in: inner.scope, renames: c.renames.merging(inner.renames) { $1 })
                    try keepClock(&d, at: path, in: inner.scope, renames: c.renames.merging(inner.renames) { $1 })
                    try keepStep(&d, at: path, in: inner.scope, renames: c.renames.merging(inner.renames) { $1 })
                    if let ns = inner.namespace { CastMembers.namespacing(&d, group: ns) }
                    read.groups[known] = try table(d, at: path, in: inner.scope)
                    read.groupWritten[known] = name
                    if let copy { read.groupCopies[known] = copy }
                    out.append(inner)
                }
            }
            contexts[name] = out
            return out
        }
        for name in writtenGroups.keys.sorted() { _ = try copies(of: name) }

        for e in entries {
            let up = parent(e.values)
            try literal(e.values, at: e.path)
            let above = try up.map { try copies(of: $0) } ?? [root]
            for c in above where !c.leftOut {
                var each: Repeat?
                if let v = e.values["each"] {
                    let filled = c.fields.isEmpty ? v : try fill(v, fields: c.fields, from: c.from, at: "\(e.path).each")
                    each = try repeats(filled, at: "\(e.path).each", in: c.scope)
                }
                for k in 0..<(each?.n ?? 1) {
                    var d = e.values
                    var scope = c.scope
                    var copy: SceneLayout.Copy?
                    var fields = c.fields, from = c.from
                    if let each {
                        scope.each = (k, each.n)
                        copy = SceneLayout.Copy(index: k, count: each.n, label: each.label(k))
                        if each.list != nil {
                            fields.merge(each.values(k, source: each.name.flatMap { n in env.data.entries.first { $0.name == n }?.source.described })) { $1 }
                            from.append(named(each.name, or: "\(e.path).each"))
                        }
                    }
                    d["each"] = nil
                    // A copy over a list has its row filled in before anything else reads it.
                    if !fields.isEmpty { d = try fill(d, fields: fields, from: from, at: e.path) as! [String: Any] }
                    if up != nil { d["in"] = c.group }
                    if let hide = try hidden(d["hide"], at: "\(e.path).hide", in: scope) {
                        if hide {
                            let id = (d["id"] as? String).map { $0 + c.suffix + (each == nil ? "" : "-\(k + 1)") }
                            read.leftOut[id ?? (e.path + (each == nil ? "" : "[\(k)]"))] = "\(e.path).hide"
                            continue
                        }
                        d["hide"] = false
                    }
                    try keepBehaviors(&d, at: e.path, in: scope, renames: c.renames, env: env, beats: scope.beats, group: d["cast-member"] != nil || d["take"] != nil)
                    renaming(&d, c.renames)
                    if let id = d["id"] as? String { d["id"] = id + c.suffix + (each == nil ? "" : "-\(k + 1)") }
                    try make()
                    try keepWith(&d, at: e.path, in: scope, renames: c.renames)
                    try keepFrame(&d, at: e.path, in: scope, renames: c.renames)
                    try keepClock(&d, at: e.path, in: scope, renames: c.renames)
                    try keepStep(&d, at: e.path, in: scope, renames: c.renames)
                    if let ns = c.namespace { CastMembers.namespacing(&d, group: ns) }
                    read.shapes.append(try table(d, at: e.path, in: scope))
                    read.copies.append(copy)
                }
            }
        }
        return read
    }

}
