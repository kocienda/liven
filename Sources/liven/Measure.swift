import Foundation
import LivenKit

/// `liven measure`: a surface's faults as numbers, painting nothing. What is measured is a measure file's
/// (`<name>.measure.toml`, `MeasureSpec`) or the flags': `--surface` names the one measured, its folds always and,
/// with `--over` given once or more, its clearance over those; a flag beside a measure file stands in for the file's
/// value. Each setting is a load of the member, `--with <setting>:<name>=<value>,…` naming one and a plain
/// `--with <name>=<value>` giving a param to every one, and the surfaces are read as drawn at `--at` (0 with none) by
/// `Scene.surfaceReading(at:)`. `--seam` given once or more measures the seams the surface makes with those, along
/// their borders within `--reach`, and `--sweep <name>=<from>..<to>/<count>` loads every setting at each value of one
/// param, a row a value, the loads at once on threads of their own, each its share of the cores, and the rows' measures across the cores. Every length is in the member's
/// own px, and in mm beside it with `--mm`, how many of its px make a mm. `--from <x>,<y>,<z>`, given once or more,
/// counts only what is seen from one of those ways in the member's own space. A cast member is loaded in the
/// expression, through the view and at the jaunt `--expression`, `--view` and `--jaunt` give, as `liven check` loads it.
/// `--places` says how many places each measure lists, `--except <x>,<y>,<z>,<radius>`, given once or more, a sphere in
/// the member's space inside which none is listed or counted, and `--grid <rings a..b> <round c..d>` prints the measured
/// surface's vertices in that block of a mesh of rings in space, in px and with `--mm` in mm, those at its written rings
/// and places alone or, with `--every`, every drawn vertex in the block at its own fractional ring and place.
/// `--section <x>,<y>,<z>,<nx>,<ny>,<nz>`, given once or more, measures nothing: it prints each plane's cut of the
/// member's surfaces (`SurfaceSection`), a line a run, of every surface or of those `--surface` names, at the one
/// setting plain `--with`s give, the plane's point and the cut's points in mm with `--mm`.
/// `--points` measures nothing either: it prints the member's surfaces as drawn, of every surface or of those
/// `--surface` names, in the member's own px: a `v <n> <x> <y> <z>` line a vertex, an `f <a> <b> <c>` line a
/// triangle and a `place <name> <n>` line for each point a cage names, at the vertex that stands at its limit place.
func runMeasure() -> Never {
    let given = positional[0]
    if let planes = options["--section"] { runSection(given, planes) }
    if options["--points"] != nil { runSection(given, [], points: true) }
    var spec: MeasureSpec
    do {
        if given.hasSuffix(".measure.toml") {
            spec = try MeasureSpec(contentsOf: URL(fileURLWithPath: given))
            if let name = options["--surface"]?.last { spec.surface = name }
        } else {
            guard let name = options["--surface"]?.last else { fail("measure needs --surface <name>, or a measure file: the surface measured", code: 2) }
            spec = MeasureSpec(surface: name)
        }
        try spec.apply(withFlags: options["--with"] ?? [])
    } catch {
        fail("\(error)", code: 2)
    }
    func number(_ flag: String, _ what: String) -> Double? {
        guard let text = options[flag]?.last else { return nil }
        guard let x = Double(text), x.isFinite else { fail("\(flag) is \(what), not `\(text)`", code: 2) }
        return x
    }
    if let over = options["--over"] { spec.over = over }
    if let seams = options["--seam"] { spec.seams = seams }
    if let also = options["--also"] { spec.also = also }
    if let text = options["--sweep"]?.last {
        do { spec.sweep = try Sweep(text) } catch { fail("--sweep \(error)", code: 2) }
    }
    if let x = number("--at", "a time in seconds") { spec.at = x }
    if let x = number("--floor", "a thickness in the member's px") { spec.floor = x }
    if let x = number("--angle", "a turn in degrees") {
        guard x > 0, x < 180 else { fail("--angle is a turn between 0 and 180 degrees, not `\(x)`", code: 2) }
        spec.angle = x
    }
    if let x = number("--mm", "how many of the member's px make a mm") {
        guard x > 0 else { fail("--mm is how many of the member's px make a mm, a number above 0", code: 2) }
        spec.mm = x
    }
    if let x = number("--size", "the height in pixels the member is drawn at") {
        guard x > 0 else { fail("--size is the height in pixels the member is drawn at, a number above 0", code: 2) }
        spec.size = x
    }
    if let x = number("--reach", "a length in the member's px") {
        guard x > 0 else { fail("--reach is a length in the member's px, a number above 0", code: 2) }
        spec.reach = x
    }
    if options["--reach"] != nil, spec.seams.isEmpty { fail("--reach is for a seam: name the surfaces it meets with --seam", code: 2) }
    if options["--floor"] != nil, spec.over.isEmpty { fail("--floor is for a clearance: name the surfaces under it with --over", code: 2) }
    if let text = options["--light"]?.last {
        let v = text.split(separator: ",").compactMap { Double($0.trimmingCharacters(in: .whitespaces)) }
        guard v.count == 3, v.allSatisfy(\.isFinite), v.contains(where: { $0 != 0 }) else { fail("--light is the way toward the light, <x>,<y>,<z> not all 0, not `\(text)`", code: 2) }
        spec.light = SIMD3(v[0], v[1], v[2])
    }
    if let x = number("--area", "an area in the member's px²") {
        guard x > 0 else { fail("--area is an area in the member's px², a number above 0", code: 2) }
        spec.area = x
    }
    if let x = number("--depth", "a length in the member's px") {
        guard x > 0 else { fail("--depth is a length in the member's px, a number above 0", code: 2) }
        spec.depth = x
    }
    if let text = options["--places"]?.last {
        guard let n = Int(text), n >= 1 else { fail("--places is how many places each measure lists, a whole number 1 or more, not `\(text)`", code: 2) }
        spec.places.count = n
    }
    if let spheres = options["--except"] {
        spec.places.except = spheres.map { text in
            let v = text.split(separator: ",").compactMap { Double($0.trimmingCharacters(in: .whitespaces)) }
            guard v.count == 4, v.allSatisfy(\.isFinite), v[3] > 0 else { fail("--except is a sphere in the member's space, <x>,<y>,<z>,<radius> with a radius above 0, not `\(text)`", code: 2) }
            return PlaceRule.Sphere(at: SIMD3(v[0], v[1], v[2]), radius: v[3])
        }
    }
    if let block = options["--grid"] {
        do { spec.grid = try GridBlock(rings: block[0], round: block[1]) } catch { fail("\(error)", code: 2) }
        spec.grid?.every = options["--every"] != nil
    }
    if let ways = options["--from"] {
        spec.from = ways.map { text in
            let v = text.split(separator: ",").compactMap { Double($0.trimmingCharacters(in: .whitespaces)) }
            guard v.count == 3, v.allSatisfy(\.isFinite), v.contains(where: { $0 != 0 }) else { fail("--from is a way toward the viewer in the member's space, <x>,<y>,<z> not all 0, not `\(text)`", code: 2) }
            return SIMD3(v[0], v[1], v[2])
        }
    }
    if options["--depth"] != nil, spec.over.isEmpty || spec.from.isEmpty {
        fail("--depth is for what shows through: name the surfaces under it with --over and the ways it is seen from with --from", code: 2)
    }
    if let x = number("--window", "a length in the member's px") {
        guard x > 0 else { fail("--window is a length in the member's px, a number above 0", code: 2) }
        spec.window = x
    }

    // The member: the measure file's, else the file given, else a member of a style's cast by its name.
    let url = spec.member ?? URL(fileURLWithPath: given)
    let builtIn = spec.member != nil || FileManager.default.fileExists(atPath: url.path) || given.contains("/") || given.contains(".") ? nil
        : StyleCast.of(look: options["--style"]?.last ?? "tug", styles: styles).file(named: given)
    let isMember = builtIn != nil || CastMemberFile.isCastMember(url)
    if !isMember {
        if spec.size != nil || spec.swept.contains(where: { !$0.with.isEmpty }) || ["--expression", "--view", "--jaunt"].contains(where: { options[$0] != nil }) {
            fail("settings, a sweep, --size, --with, --expression, --view and --jaunt are for a cast member's file: a movie writes its own", code: 2)
        }
    }
    let jaunt = castMemberJaunt()
    do {
        let rows = try spec.run { setting in
            isMember
                ? try loadDrawing(castMember: builtIn ?? url, style: options["--style"]?.last, styles: styles, moves: moves, fonts: fonts, behaviors: behaviors, bingo: bingo, size: spec.size, with: setting.with,
                                  expression: options["--expression"]?.last, view: options["--view"]?.last, jaunt: jaunt)
                : try loadDrawing(scene: url, style: options["--style"]?.last, styles: styles, props: props, moves: moves, fonts: fonts, behaviors: behaviors, bingo: bingo)
        }
        for line in spec.lines(rows) { print(line) }
    } catch {
        fail("\(error)")
    }
    exit(0)
}

/// `liven measure --section`: each plane's cut of the member's surfaces, printed and nothing measured.
func runSection(_ given: String, _ planes: [String], points: Bool = false) -> Never {
    var spec = MeasureSpec(surface: "")
    var sections: [SurfaceSection] = []
    do {
        try spec.apply(withFlags: options["--with"] ?? [])
        sections = try planes.map { try SurfaceSection($0) }
    } catch {
        fail("\(error)", code: 2)
    }
    guard spec.settings.count == 1 else { fail("--section cuts the member at one setting: give its params with plain --with <name>=<value>", code: 2) }
    var mm: Double?
    if let text = options["--mm"]?.last {
        guard let x = Double(text), x > 0 else { fail("--mm is how many of the member's px make a mm, a number above 0", code: 2) }
        mm = x
    }
    let size = options["--size"]?.last.flatMap { Double($0) }
    let at = options["--at"]?.last.flatMap { Double($0) } ?? 0
    let url = URL(fileURLWithPath: given)
    let named = options["--surface"].map { Set($0) }
    do {
        let drawing = CastMemberFile.isCastMember(url)
            ? try loadDrawing(castMember: url, style: options["--style"]?.last, styles: styles, moves: moves, fonts: fonts, behaviors: behaviors, bingo: bingo, size: size, with: spec.settings[0].with,
                              expression: options["--expression"]?.last, view: options["--view"]?.last, jaunt: castMemberJaunt())
            : try loadDrawing(scene: url, style: options["--style"]?.last, styles: styles, props: props, moves: moves, fonts: fonts, behaviors: behaviors, bingo: bingo)
        guard let scene = drawing as? Scene else { fail("measure reads a movie of shapes or a cast member's file") }
        let reading = scene.surfaceReading(at: at, named: nil)
        if points {
            var base = 0
            for surface in reading.surfaces where named?.contains(surface.name) ?? true {
                print("# surface \(surface.name), \(surface.kind), step \(surface.step)")
                for i in surface.points.indices {
                    let p = surface.memberPoint(i)
                    print(String(format: "v %d %.4f %.4f %.4f", base + i, p.x, p.y, p.z))
                }
                for t in stride(from: 0, to: surface.indices.count, by: 3) {
                    print("f \(base + Int(surface.indices[t])) \(base + Int(surface.indices[t + 1])) \(base + Int(surface.indices[t + 2]))")
                }
                for place in surface.named { print("place \(place.name) \(base + place.vertex)") }
                base += surface.points.count
            }
        }
        for var section in sections {
            if let mm { section.at *= mm }
            section.cut(reading, named: named)
            for line in section.text(mm: mm) { print(line) }
        }
    } catch {
        fail("\(error)")
    }
    exit(0)
}
