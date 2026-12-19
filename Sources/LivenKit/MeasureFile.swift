import Foundation
import simd

/// What `liven measure` measures, written down once: the member, the surface and the surfaces under it, the floor, the
/// angle, and the settings it is loaded in, each named, so a check of a surface is one command and the same every time.
///
/// A measure file, `<name>.measure.toml`, says:
///
/// - `member`, required: the cast member's file or the movie measured, relative to the measure file's folder unless
///   absolute;
/// - `surface`, required: the surface measured, by its whole name or its shape's `id`;
/// - `over`: the surfaces under it, a name or a list of names, whose clearance is measured where any is given;
/// - `floor` (member px, 0 by default), `angle` (degrees, 120 by default, between 0 and 180), `mm` (how many of the
///   member's px make a mm), `at` (seconds, 0 by default) and `size` (the height in px a member is drawn at);
/// - for a toned surface, `light` (the way toward the light in the world, x right, y up and z toward the viewer; the
///   surface's own light by default), `area` (member px², 200 by default, under which an island of one tone is
///   counted) and `window` (member px, 24 by default, the length of tone edge a smooth curve is fitted over);
/// - `depth` (member px, 30 by default): how far behind a vertex of a surface under it the measured surface is looked
///   for, by which what shows through is counted (`ShowsThrough`);
/// - `also`: more toned surfaces, a name or a list of names, whose tones are measured with the measured surface's,
///   each reported, for a band of shade that lies across two surfaces;
/// - `[map]`: a tone map (`ToneMap`), the band read from one view as text and as numbers: `from`, the way toward the
///   viewer in the member's own space, and `box`, two corners in it, both required; `step` (member px, the distance
///   between the rays its numbers are read from, `ToneMapSpec.standardStep` by default), `tongue` (member px, how
///   far a stretch of edge must stray from a smooth curve to count, `ToneMapSpec.standardTongue` by default) and `columns`
///   (how many characters wide its picture is printed, 64 by default);
/// - `seam`: the surfaces the measured one meets, a name or a list of names, each seam measured along the two
///   surfaces' open borders within `reach` (member px, 8 by default) of the other;
/// - `places` (5 by default, and 12 of what shows through): how many places each measure lists; and `except`, a list of
///   spheres in the member's own space, each `{ at = [x, y, z], radius = r }` in px, inside which no place is listed or
///   counted (`PlaceRule`);
/// - `from`: a way toward the viewer in the member's own space (x right, y up, z toward the viewer), three numbers, or
///   a list of them, by which every measure counts only what is seen from one of them (`SurfaceSight`); with none, the
///   whole surface is measured, its hidden parts too;
/// - `sweep`: one param swept, `<name>=<from>..<to>/<count>`, every setting loaded at each of `count` values evenly
///   from `from` to `to`, a row a value;
/// - `[with]`: params given in every setting;
/// - `[[setting]]`: each a `name`, unique, and a `with` table of params laid over `[with]`'s, in the order written.
///   A file with none measures one setting, `[with]`'s alone.
///
/// Anything else is refused with the file and the key named.
public struct MeasureSpec {
    /// One setting the member is loaded in: its name, nil for the one setting a measure has when none is named, and
    /// the params it is given.
    public struct Setting {
        public var name: String?
        public var with: [String: Any]
        public init(name: String?, with: [String: Any]) {
            self.name = name
            self.with = with
        }
    }

    /// The keys a measure file holds at its top.
    public static let keys = ["member", "surface", "over", "floor", "angle", "mm", "at", "size", "light", "area", "window", "depth", "also", "map", "seam", "reach", "places", "except", "from", "sweep", "with", "setting"]
    /// The keys a `[[setting]]` holds.
    public static let settingKeys = ["name", "with"]

    public var member: URL?
    public var surface: String
    public var over: [String] = []
    public var floor = 0.0
    public var angle = 120.0
    public var mm: Double?
    public var at = 0.0
    public var size: Double?
    /// The way toward the light the tones are read under, in the world; nil for the surface's own.
    public var light: SIMD3<Double>?
    public var area = 200.0
    public var window = 24.0
    /// How far behind a vertex under it, member px, shows-through looks for the measured surface.
    public var depth = SurfaceMeasures.showDepth
    /// The surfaces whose seams with the measured one are measured.
    public var seams: [String] = []
    /// More toned surfaces whose tones are measured with the measured one's, in the order named.
    public var also: [String] = []
    /// The tone map asked for, if any.
    public var map: ToneMapSpec?
    public var reach = 8.0
    /// How many places each measure lists, and the spheres inside which none is listed or counted.
    public var places = PlaceRule.all
    /// With `--grid`, the block of the measured surface's rings whose vertices are printed.
    public var grid: GridBlock?
    /// The ways toward the viewer, in the member's own space, from which what is measured must be seen; none for all.
    public var from: [SIMD3<Double>] = []
    /// The param swept, laid over the settings by `run`.
    public var sweep: Sweep?
    /// The params `[with]` gives every setting.
    public var common: [String: Any] = [:]
    public var settings: [Setting] = [Setting(name: nil, with: [:])]

    public init(member: URL? = nil, surface: String) {
        self.member = member
        self.surface = surface
    }

    /// Reads a measure file strictly, each refusal naming the file and the key.
    public init(contentsOf url: URL) throws {
        let file = url.standardizedFileURL
        let folder = file.deletingLastPathComponent()
        func refuse(_ key: String, _ why: String) -> LivenError { LivenError("\(file.path): `\(key)` \(why)") }
        let values: [String: Any]
        do { values = try SceneFile(contentsOf: file).values } catch { throw LivenError("\(file.path): \(error)") }
        if let stray = values.keys.sorted().first(where: { !MeasureSpec.keys.contains($0) }) {
            throw refuse(stray, "is not a key of a measure file; it says \(MeasureSpec.keys.map { "`\($0)`" }.joined(separator: ", "))")
        }
        func text(_ key: String) throws -> String? {
            guard let value = values[key] else { return nil }
            guard let s = value as? String, !s.isEmpty else { throw refuse(key, "is a string that is not empty") }
            return s
        }
        func number(_ key: String) throws -> Double? {
            guard let value = values[key] else { return nil }
            guard let x = MeasureSpec.number(value), x.isFinite else { throw refuse(key, "is a number") }
            return x
        }
        guard let written = try text("member") else { throw refuse("member", "is missing: it names the member measured") }
        let member = written.hasPrefix("/") ? URL(fileURLWithPath: written) : folder.appendingPathComponent(written)
        guard FileManager.default.fileExists(atPath: member.path) else { throw refuse("member", "\(member.standardizedFileURL.path) does not exist") }
        guard let surface = try text("surface") else { throw refuse("surface", "is missing: it names the surface measured") }
        self.init(member: member.standardizedFileURL, surface: surface)
        if let over = values["over"] {
            if let one = over as? String, !one.isEmpty { self.over = [one] }
            else if let list = over as? [Any], !list.isEmpty, let names = list as? [String], !names.contains(where: \.isEmpty) { self.over = names }
            else { throw refuse("over", "is a surface's name or a list of them") }
        }
        if let x = try number("floor") { floor = x }
        if let x = try number("angle") {
            guard x > 0, x < 180 else { throw refuse("angle", "is a turn between 0 and 180 degrees, not \(x)") }
            angle = x
        }
        if let x = try number("mm") {
            guard x > 0 else { throw refuse("mm", "is how many of the member's px make a mm, a number above 0") }
            mm = x
        }
        if let x = try number("at") { at = x }
        if let x = try number("size") {
            guard x > 0 else { throw refuse("size", "is the height in px the member is drawn at, a number above 0") }
            size = x
        }
        if let given = values["light"] {
            guard let list = given as? [Any], list.count == 3, case let v = list.compactMap(MeasureSpec.number), v.count == 3,
                  v.allSatisfy(\.isFinite), v.contains(where: { $0 != 0 }) else { throw refuse("light", "is the way toward the light, three numbers not all 0") }
            light = SIMD3(v[0], v[1], v[2])
        }
        if let x = try number("area") {
            guard x > 0 else { throw refuse("area", "is an area in member px², a number above 0") }
            area = x
        }
        if let x = try number("window") {
            guard x > 0 else { throw refuse("window", "is a length in member px, a number above 0") }
            window = x
        }
        if let x = try number("depth") {
            guard x > 0 else { throw refuse("depth", "is a length in member px, a number above 0") }
            depth = x
        }
        if let seam = values["seam"] {
            if let one = seam as? String, !one.isEmpty { seams = [one] }
            else if let list = seam as? [Any], !list.isEmpty, let names = list as? [String], !names.contains(where: \.isEmpty) { seams = names }
            else { throw refuse("seam", "is a surface's name or a list of them") }
        }
        if let given = values["also"] {
            if let one = given as? String, !one.isEmpty { also = [one] }
            else if let list = given as? [Any], !list.isEmpty, let names = list as? [String], !names.contains(where: \.isEmpty) { also = names }
            else { throw refuse("also", "is a toned surface's name or a list of them") }
        }
        if let given = values["map"] {
            map = try MeasureSpec.map(given, refuse: refuse)
        }
        if let x = try number("reach") {
            guard x > 0 else { throw refuse("reach", "is a length in member px, a number above 0") }
            reach = x
        }
        if values["reach"] != nil, seams.isEmpty { throw refuse("reach", "is for a seam: name the surfaces it meets with `seam`") }
        if let given = values["places"] {
            guard let n = given as? Int, n >= 1 else { throw refuse("places", "is how many places each measure lists, a whole number 1 or more") }
            places.count = n
        }
        if let given = values["except"] {
            let what = "is a list of spheres in the member's space, each `{ at = [x, y, z], radius = r }` with r above 0"
            guard let list = given as? [Any] else { throw refuse("except", what) }
            places.except = try list.map { item in
                guard let table = item as? [String: Any], Set(table.keys) == ["at", "radius"], let at = table["at"] as? [Any], at.count == 3,
                      case let v = at.compactMap(MeasureSpec.number), v.count == 3, v.allSatisfy(\.isFinite),
                      let r = table["radius"].flatMap(MeasureSpec.number), r.isFinite, r > 0 else { throw refuse("except", what) }
                return PlaceRule.Sphere(at: SIMD3(v[0], v[1], v[2]), radius: r)
            }
        }
        if let given = values["from"] {
            let what = "is a way toward the viewer, three numbers not all 0, or a list of them"
            func way(_ item: Any) -> SIMD3<Double>? {
                guard let list = item as? [Any], list.count == 3, case let v = list.compactMap(MeasureSpec.number), v.count == 3,
                      v.allSatisfy(\.isFinite), v.contains(where: { $0 != 0 }) else { return nil }
                return SIMD3(v[0], v[1], v[2])
            }
            if let one = way(given) { from = [one] }
            else if let list = given as? [Any], !list.isEmpty, case let ways = list.compactMap(way), ways.count == list.count { from = ways }
            else { throw refuse("from", what) }
        }
        if let text = try text("sweep") {
            do { sweep = try Sweep(text) } catch { throw refuse("sweep", "\(error)") }
        }
        if values["depth"] != nil, over.isEmpty || from.isEmpty {
            throw refuse("depth", "is for what shows through: name the surfaces under it with `over` and the ways it is seen from with `from`")
        }
        if values["floor"] != nil, over.isEmpty { throw refuse("floor", "is for a clearance: name the surfaces under it with `over`") }
        var base: [String: Any] = [:]
        if let with = values["with"] {
            guard let table = with as? [String: Any] else { throw refuse("with", "is a table of params") }
            base = table
            common = table
        }
        guard let list = values["setting"] else {
            settings = [Setting(name: nil, with: base)]
            return
        }
        guard let tables = list as? [Any], !tables.isEmpty else { throw refuse("setting", "is a list of `[[setting]]` tables") }
        var names: Set<String> = []
        settings = []
        for (index, item) in tables.enumerated() {
            guard let table = item as? [String: Any] else { throw refuse("setting", "\(index + 1) is not a table") }
            func refuseSetting(_ key: String, _ why: String) -> LivenError {
                LivenError("\(file.path): setting \(index + 1)\((table["name"] as? String).map { " (\($0))" } ?? ""), `\(key)` \(why)")
            }
            if let stray = table.keys.sorted().first(where: { !MeasureSpec.settingKeys.contains($0) }) {
                throw refuseSetting(stray, "is not a key of a setting; it says `name` and `with`, its params in `with`")
            }
            guard let name = table["name"] as? String, !name.isEmpty else { throw refuseSetting("name", "is missing: a setting is named") }
            guard names.insert(name).inserted else { throw refuseSetting("name", "\"\(name)\" is given twice") }
            var with = base
            if let given = table["with"] {
                guard let params = given as? [String: Any] else { throw refuseSetting("with", "is a table of params") }
                with.merge(params) { $1 }
            }
            settings.append(Setting(name: name, with: with))
        }
    }

    /// The keys a `[map]` holds.
    public static let mapKeys = ["from", "box", "step", "tongue", "columns"]

    /// A `[map]` table read strictly.
    static func map(_ given: Any, refuse: (String, String) -> LivenError) throws -> ToneMapSpec {
        let named = mapKeys.map { "`\($0)`" }.joined(separator: ", ")
        guard let table = given as? [String: Any] else { throw refuse("map", "is a table of \(named)") }
        if let stray = table.keys.sorted().first(where: { !mapKeys.contains($0) }) {
            throw refuse("map.\(stray)", "is not a key of a tone map; it says \(named)")
        }
        func point(_ item: Any?) -> SIMD3<Double>? {
            guard let list = item as? [Any], list.count == 3, case let v = list.compactMap(MeasureSpec.number), v.count == 3, v.allSatisfy(\.isFinite) else { return nil }
            return SIMD3(v[0], v[1], v[2])
        }
        guard let from = point(table["from"]), from != .zero else { throw refuse("map.from", "is the way toward the viewer, three numbers not all 0") }
        guard let corners = table["box"] as? [Any], corners.count == 2, let a = point(corners[0]), let b = point(corners[1]), a != b else {
            throw refuse("map.box", "is two corners in the member's space, `[[x, y, z], [x, y, z]]`, apart")
        }
        var spec = ToneMapSpec(from: from, box: (simd_min(a, b), simd_max(a, b)))
        if let given = table["step"] {
            guard let x = MeasureSpec.number(given), x.isFinite, x > 0 else { throw refuse("map.step", "is a length in member px, a number above 0") }
            spec.step = x
        }
        if let given = table["tongue"] {
            guard let x = MeasureSpec.number(given), x.isFinite, x > 0 else { throw refuse("map.tongue", "is a length in member px, a number above 0") }
            spec.tongue = x
        }
        if let given = table["columns"] {
            guard let n = given as? Int, n >= 4, n <= 400 else { throw refuse("map.columns", "is how many characters wide the map is, a whole number from 4 to 400") }
            spec.columns = n
        }
        let view = MapView(spec)
        let rays = (view.width / spec.step + 1) * (view.height / spec.step + 1)
        guard rays <= 4_000_000 else {
            throw refuse("map.step", String(format: "reads %.0f rays over the box; make the step larger or the box smaller, to 4,000,000 at most", rays))
        }
        return spec
    }

    /// A number however the reader typed it.
    static func number(_ value: Any) -> Double? {
        if value is Bool { return nil }
        if let i = value as? Int { return Double(i) }
        return value as? Double
    }

    /// The settings `--with` flags give, in the order given: a flag `<setting>:<name>=<value>[,<name>=<value>…]`
    /// names a setting of its own, and a plain `<name>=<value>` gives a param to every setting. Nil where no flag names
    /// a setting, the plain params then in `common`. A value is a number where it reads as one, `true` or `false` as a
    /// flag, and anything else a word.
    public static func settings(flags: [String]) throws -> (named: [Setting]?, common: [String: Any]) {
        var common: [String: Any] = [:]
        var named: [Setting] = []
        for flag in flags {
            guard let eq = flag.firstIndex(of: "="), eq != flag.startIndex else { throw LivenError("--with is <name>=<value> or <setting>:<name>=<value>,…, not `\(flag)`") }
            if let colon = flag[..<eq].firstIndex(of: ":") {
                let name = String(flag[..<colon])
                guard !name.isEmpty else { throw LivenError("--with names a setting before its `:`, not `\(flag)`") }
                guard !named.contains(where: { $0.name == name }) else { throw LivenError("--with names the setting `\(name)` twice") }
                var with: [String: Any] = [:]
                for pair in flag[flag.index(after: colon)...].split(separator: ",", omittingEmptySubsequences: false) {
                    let (key, value) = try param(String(pair), in: flag)
                    with[key] = value
                }
                named.append(Setting(name: name, with: with))
            } else {
                let (key, value) = try param(flag, in: flag)
                common[key] = value
            }
        }
        return (named.isEmpty ? nil : named, common)
    }

    static func param(_ pair: String, in flag: String) throws -> (String, Any) {
        guard let eq = pair.firstIndex(of: "="), eq != pair.startIndex else { throw LivenError("--with gives each param as <name>=<value>, and `\(pair)` of `\(flag)` is not") }
        let name = String(pair[..<eq]), text = String(pair[pair.index(after: eq)...])
        if let n = Int(text) { return (name, n) }
        if let x = Double(text), x.isFinite { return (name, x) }
        if text == "true" || text == "false" { return (name, text == "true") }
        return (name, text)
    }

    /// The settings with `--with` flags laid over them: settings the flags name replace the file's, and plain params
    /// are given in every setting.
    public mutating func apply(withFlags flags: [String]) throws {
        let (named, given) = try MeasureSpec.settings(flags: flags)
        if let named { settings = named.map { Setting(name: $0.name, with: common.merging($0.with) { $1 }) } }
        for i in settings.indices { settings[i].with.merge(given) { $1 } }
    }
}

/// One setting's measures: its name, its folds and, where the measure names surfaces under, its clearance.
public struct MeasureRow {
    public var setting: String?
    public var folds: Folds
    public var clearance: Clearance?
    /// With `from` and `over`, what shows through the surface.
    public var shows: ShowsThrough?
    /// For a toned surface, its tones.
    public var tones: Tones?
    /// The tones of the surfaces `also` names, in the order named.
    public var alsoTones: [Tones] = []
    /// Its seams with the surfaces `seam` names, in the order named.
    public var seams: [Seam] = []
    /// With `[map]`, the band read from its view.
    public var map: ToneMap?
    /// With `from`, how many of the measured surface's vertices are seen, of how many.
    public var seen: (Int, Int)?
    /// Whether the measured surface is painted in the lit finish, which has no tones.
    public var lit = false
    /// With `--grid`, the block's vertices.
    public var grid: [GridPoint]?
}

/// A block of a mesh of rings in space, `--grid <rings a..b> <round c..d>`: the rings from `a` to `b` and the places
/// round from `c` to `d`, each counted as its member's `surface` function counts them.
public struct GridBlock {
    public var rings: ClosedRange<Int>
    public var round: ClosedRange<Int>
    /// Whether every vertex inside the block is listed, those between the written places too, each at its own
    /// address (`--every`), and not only those at a whole ring and a whole place round.
    public var every = false

    /// Reads the two ranges, each `<from>..<to>` in whole numbers, `from` no more than `to`.
    public init(rings: String, round: String) throws {
        func range(_ text: String, _ what: String) throws -> ClosedRange<Int> {
            let parts = text.components(separatedBy: "..")
            guard parts.count == 2, let a = Int(parts[0]), let b = Int(parts[1]), a >= 0, a <= b else {
                throw LivenError("--grid's \(what) are <from>..<to>, whole numbers from 0 with from no more than to, as `10..14`, not `\(text)`")
            }
            return a ... b
        }
        self.rings = try range(rings, "rings")
        self.round = try range(round, "places round")
    }
}

/// One vertex of a `GridBlock`: its ring, its place round and its point in its member's own space, px.
public struct GridPoint {
    public var ring: Int
    public var round: Int
    /// Its ring and place round as the surface holds them, a fraction between the written places.
    public var at: SIMD2<Double> = .zero
    public var member: SIMD3<Double>
}

/// One param swept: its name and the values it takes, evenly from the first to the last.
public struct Sweep {
    public var param: String
    public var values: [Double]

    /// Reads `<name>=<from>..<to>/<count>`, `count` 2 or more.
    public init(_ text: String) throws {
        let form = "is <name>=<from>..<to>/<count>, as `brow=0.02..0.1/5`, not `\(text)`"
        guard let eq = text.firstIndex(of: "="), eq != text.startIndex, let dots = text.range(of: ".."), let slash = text.lastIndex(of: "/"),
              eq < dots.lowerBound, dots.upperBound <= slash else { throw LivenError(form) }
        let from = Double(text[text.index(after: eq) ..< dots.lowerBound]), to = Double(text[dots.upperBound ..< slash])
        guard let from, let to, from.isFinite, to.isFinite, let count = Int(text[text.index(after: slash)...]) else { throw LivenError(form) }
        guard count >= 2, count <= 1000 else { throw LivenError("sweeps from 2 to 1000 values, not \(count)") }
        param = String(text[..<eq])
        values = (0..<count).map { from + (to - from) * Double($0) / Double(count - 1) }
    }
}

extension MeasureSpec {
    /// Loads the member in each setting through `load` and measures it, a row a setting in the order given. The
    /// settings are loaded `atOnce` at a time (by default as many as there are workers, and no more than there are
    /// settings), each on a thread of its own with its load's splits held to its share of the workers, so a table of
    /// five costs about what five processes would; `atOnce` 1 loads them in turn, each across every worker. `load`
    /// is called from several threads at once unless `atOnce` is 1.
    public func run(atOnce: Int? = nil, load: (Setting) throws -> Drawing) throws -> [MeasureRow] {
        // The loads, keeping only the surfaces measured; then the rows' measures across the cores, since they are
        // worked on one thread each.
        let settings = swept
        let workers = Cores.workers
        let together = max(1, min(atOnce ?? workers, settings.count))
        let share = max(1, workers / together)
        let loaded = Cores.each(settings.count, workers: together) { k in
            Result { try Cores.splitting(workers: share) { try read(settings[k], load: load) } }
        }
        let loads = try loaded.map { try $0.get() }
        let names = settings.map(\.name)
        return Cores.each(loads.count, workers: workers) { k in
            let (measured, under, met, sight, block) = (loads[k].measured, loads[k].under, loads[k].met, loads[k].sight, loads[k].block)
            let alsoTones = loads[k].also.map { s in
                SurfaceMeasures.tones(of: s, light: light, area: area, window: window, seen: sight?.seen(s), rule: places)
            }
            let seen = sight?.seen(measured)
            let rule = places
            var row = MeasureRow(setting: names[k], folds: SurfaceMeasures.folds(of: measured, angle: angle, seen: seen, rule: rule),
                              clearance: under.isEmpty ? nil : SurfaceMeasures.clearance(of: measured, over: under, floor: floor, sight: sight, rule: rule),
                              shows: under.isEmpty ? nil : sight.map { SurfaceMeasures.shows(through: measured, over: under, sight: $0, depth: depth, rule: rule) },
                              tones: measured.tone.toned ? SurfaceMeasures.tones(of: measured, light: light, area: area, window: window, seen: seen, rule: rule) : nil,
                              seams: met.map { SurfaceMeasures.seam(of: measured, and: $0, reach: reach, sight: sight, rule: rule) },
                              seen: seen.map { s in (s.lazy.filter { $0 }.count, s.count) }, grid: block)
            row.alsoTones = alsoTones
            row.lit = measured.lit
            if let spec = map, let reading = loads[k].reading, !measured.lit {
                row.map = SurfaceMeasures.toneMap(reading, named: [measured] + loads[k].also, spec: spec, light: light, window: window, area: area, rule: rule)
            }
            return row
        }
    }

    /// What one setting's load gives the measures: the surface measured, those under it, those it meets at a seam,
    /// what is seen from `from` and the `--grid` block. A refusal is said with the setting's name.
    private func read(_ setting: Setting, load: (Setting) throws -> Drawing) throws -> Loaded {
        let named = setting.name.map { "setting `\($0)`: " } ?? ""
        do {
            guard let scene = try load(setting) as? Scene else { throw LivenError("measure reads a movie of shapes or a cast member's file") }
            let reading = scene.surfaceReading(at: at)
            let measured = try reading.surface(called: surface)
            let also = try also.map { name -> SurfaceReading.Surface in
                let s = try reading.surface(called: name)
                guard s.tone.toned else { throw LivenError("`also` names `\(name)`, which is \(s.lit ? "lit and has no tones" : "not toned"): its tones cannot be read") }
                return s
            }
            return Loaded(measured: measured, under: try over.map { try reading.surface(called: $0) }, met: try seams.map { try reading.surface(called: $0) },
                          sight: from.isEmpty ? nil : SurfaceSight(reading, measured: measured, from: from),
                          block: try grid.map { try SurfaceMeasures.grid(of: measured, block: $0) }, also: also, reading: map == nil ? nil : reading)
        } catch {
            throw LivenError(named + "\(error)")
        }
    }

    private struct Loaded {
        var measured: SurfaceReading.Surface
        var under: [SurfaceReading.Surface]
        var met: [SurfaceReading.Surface]
        var sight: SurfaceSight?
        var block: [GridPoint]?
        var also: [SurfaceReading.Surface]
        /// With a tone map, every surface read, which its rays meet.
        var reading: SurfaceReading?
    }

    /// The settings each load is made in: the settings, or with a sweep each setting at each of its values in turn,
    /// named by the setting and the value.
    public var swept: [Setting] {
        guard let sweep else { return settings }
        return settings.flatMap { setting in
            sweep.values.map { v in
                let value = String(format: "%g", v)
                return Setting(name: (setting.name.map { $0 + " " } ?? "") + "\(sweep.param)=\(value)", with: setting.with.merging([sweep.param: v]) { $1 })
            }
        }
    }

    /// The ways `from` gives, as `liven measure` writes them.
    var waysText: String {
        from.map { String(format: "[%g, %g, %g]", $0.x, $0.y, $0.z) }.joined(separator: ", ")
    }

    /// What `liven measure` prints: for one setting with no name its measures, and for named settings a table a row a
    /// setting, then each setting's places under its name.
    public func lines(_ rows: [MeasureRow]) -> [String] {
        func details(_ row: MeasureRow) -> [String] {
            (row.seen.map { ["seen from \(waysText): \($0.0) of \($0.1) vertices of \(row.folds.surface)"] } ?? [])
                + SurfaceMeasures.lines(row.folds, perMM: mm) + (row.clearance.map { SurfaceMeasures.lines($0, perMM: mm) } ?? [])
                + (row.shows.map { SurfaceMeasures.lines($0, perMM: mm) } ?? [])
                + (row.lit ? ["\(row.folds.surface) is lit: painted smooth, it has no tones"] : [])
                + (row.tones.map { SurfaceMeasures.lines($0, perMM: mm) } ?? []) + row.seams.flatMap { SurfaceMeasures.lines($0, perMM: mm) }
                + row.alsoTones.flatMap { SurfaceMeasures.lines($0, perMM: mm) }
                + (row.map.map { SurfaceMeasures.lines($0, perMM: mm) } ?? [])
                + (row.grid.map { SurfaceMeasures.lines(grid: $0, of: row.folds.surface, perMM: mm) } ?? [])
        }
        if rows.count == 1, rows[0].setting == nil { return details(rows[0]) }
        var header = ["setting"]
        if !over.isEmpty { header += ["least", "under \(SurfaceMeasures.length(floor, perMM: mm))"] }
        let showing = rows.contains { $0.shows != nil }
        if showing { header += ["shows"] }
        header += ["sharpest", "folds past \(String(format: "%.0f", angle))°", "crossings"]
        let toned = rows.contains { $0.tones != nil }
        if toned { header += ["islands under \(String(format: "%.0f", area)) px²", "roughest edge", "mean stray"] }
        for name in also { header += ["\(name) islands", "\(name) mean stray"] }
        let mapped = rows.contains { $0.map != nil }
        if mapped { header += ["map mean stray", "map tongues", "map islands"] }
        if !seams.isEmpty { header += ["widest seam", "sharpest seam"] }
        var table = [header]
        for row in rows {
            var cells = [row.setting ?? "as given"]
            if let c = row.clearance {
                cells += [c.least.isFinite ? SurfaceMeasures.length(c.least, perMM: mm) : "none", "\(c.under) of \(c.vertices)"]
            }
            if showing { cells += [row.shows.map { "\($0.count)" } ?? "—"] }
            cells += [String(format: "%.1f°", row.folds.sharpest), "\(row.folds.edges)", "\(row.folds.crossings)"]
            if toned {
                cells += row.tones.map { ["\($0.islands)", SurfaceMeasures.length($0.roughest, perMM: mm), SurfaceMeasures.length($0.meanStray, perMM: mm)] } ?? ["—", "—", "—"]
            }
            for k in also.indices {
                cells += k < row.alsoTones.count ? ["\(row.alsoTones[k].islands)", SurfaceMeasures.length(row.alsoTones[k].meanStray, perMM: mm)] : ["—", "—"]
            }
            if mapped {
                cells += row.map.map { [SurfaceMeasures.length($0.meanStray, perMM: mm), "\($0.tongues)", "\($0.islands)"] } ?? ["—", "—", "—"]
            }
            if !seams.isEmpty {
                let met = row.seams.filter { $0.vertices > 0 }
                cells += met.isEmpty ? ["none", "none"]
                    : [SurfaceMeasures.length(met.map(\.widest).max()!, perMM: mm), String(format: "%.1f°", met.map(\.sharpest).max()!)]
            }
            table.append(cells)
        }
        let widths = header.indices.map { k in table.map { $0[k].count }.max() ?? 0 }
        var lines = table.map { cells in
            cells.enumerated().map { k, cell in k == 0 ? cell.padding(toLength: widths[k], withPad: " ", startingAt: 0) : String(repeating: " ", count: widths[k] - cell.count) + cell }
                .joined(separator: "  ")
        }
        for row in rows {
            lines.append("")
            lines.append("\(row.setting ?? "as given"):")
            lines += details(row)
        }
        return lines
    }
}
